import httpx  # New import
from fastapi import FastAPI, Depends
from pydantic import BaseModel
from typing import List, Literal, Optional
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker, Session

# --- Database/App Config (Unchanged) ---
DATABASE_URL = "postgresql://user:password@localhost:5000/argo_db"
engine = create_engine(DATABASE_URL)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

app = FastAPI(title="ARGO AI Backend")

# --- Pydantic Models (Unchanged) ---
class ChatQuery(BaseModel):
    query: str

class FlSpotModel(BaseModel):
    x: float
    y: float

class VizData(BaseModel):
    type: Literal["profile", "map", "message", "empty"]
    spots: List[FlSpotModel] = []
    message: Optional[str] = None

# --- NEW: Text-to-SQL Agent Logic ---

OLLAMA_API_URL = "http://localhost:11434/api/generate"
OLLAMA_MODEL = "mistral"  # The model we pulled with Ollama

# This is the "RAG" part: We give the LLM the "context" it needs (our schema).
DATABASE_SCHEMA_PROMPT = """
You are an expert oceanographer and SQL assistant. Your goal is to translate plain English queries into SQL to query a PostgreSQL database with the following schema:

CREATE TABLE floats (
    wmo_id INT PRIMARY KEY,                 -- The unique float identifier
    project_name VARCHAR(100),
    float_type VARCHAR(50)                  -- e.g., 'ARGO CORE', 'BGC ARGO'
);

CREATE TABLE profiles (
    profile_id BIGSERIAL PRIMARY KEY,
    float_wmo_id INT REFERENCES floats(wmo_id), -- Foreign key
    cycle_number INT NOT NULL,
    profile_time TIMESTAMP WITH TIME ZONE NOT NULL,
    latitude DECIMAL(9, 6) NOT NULL,
    longitude DECIMAL(10, 6) NOT NULL
);

CREATE TABLE observations (
    obs_id BIGSERIAL PRIMARY KEY,
    profile_id BIGINT REFERENCES profiles(profile_id), -- Foreign key
    pressure DECIMAL(10, 3) NOT NULL,       -- Depth equivalent in dbar
    temperature DECIMAL(10, 4),
    salinity DECIMAL(10, 4),
    doxy DECIMAL(10, 4),                    -- Dissolved Oxygen
    chla DECIMAL(10, 4)                     -- Chlorophyll-a
);

RULES:
1.  You MUST respond with a single, valid PostgreSQL query.
2.  Do NOT include any other text, explanations, or markdown (like ```sql).
3.  For profile plots (temperature, salinity vs. pressure), you MUST select 'pressure' as the Y-axis and the parameter (e.g., 'salinity') as the X-axis.
4.  Always join 'profiles' and 'observations' using 'profile_id'.
5.  `latitude` is positive in the Northern Hemisphere, negative in the Southern.
6.  `longitude` is positive East of Greenwich, negative West.

Query: "{user_query}"
SQL: 
"""

async def get_sql_from_query(user_query: str) -> str:
    """
    Uses the LLM to convert a user query into a SQL statement.
    """
    prompt = DATABASE_SCHEMA_PROMPT.format(user_query=user_query)
    
    async with httpx.AsyncClient(timeout=30.0) as client:
        try:
            response = await client.post(
                OLLAMA_API_URL,
                json={
                    "model": OLLAMA_MODEL,
                    "prompt": prompt,
                    "stream": False,
                    "options": {"stop": ["\n", ";"]} # Stop when SQL is done
                },
            )
            response.raise_for_status()
            
            # The response from Ollama is a JSON object
            data = response.json()
            sql_query = data.get("response", "").strip()
            
            # Clean up the query (remove newlines, etc.)
            sql_query = " ".join(sql_query.split())
            
            if not sql_query.upper().startswith("SELECT"):
                raise ValueError("LLM did not return a valid SELECT query.")
                
            print(f"[LLM Generated SQL]: {sql_query}")
            return sql_query
            
        except Exception as e:
            print(f"Error calling LLM: {e}")
            return f"Error: {e}" # We'll return the error for debugging


# --- UPDATED: The API Endpoint ---
@app.post("/chat", response_model=VizData)
async def handle_chat_query(
    query: ChatQuery, 
    db: Session = Depends(get_db)
) -> VizData:
    
    q = query.query.lower()

    if "test connection" in q:
        # ... (test connection logic is unchanged)
        try:
            db.execute(text("SELECT 1"))
            return VizData(type="message", message="✅ Database connection successful!")
        except Exception as e:
            return VizData(type="message", message=f"🔥 Database connection FAILED: {e}")

    # --- THIS IS THE NEW "AI" LOGIC ---
    try:
        # 1. Get SQL from LLM
        sql_query = await get_sql_from_query(query.query)
        
        if sql_query.startswith("Error:"):
            return VizData(type="message", message=sql_query)

        # 2. Execute the SQL (This is the "Query" part)
        #    WARNING: In production, you'd sanitize this. For a PoC, we trust our LLM.
        result = db.execute(text(sql_query))
        
        # 3. Format the results
        # We assume the LLM followed our prompt (e.g., SELECT salinity, pressure)
        # The first column is 'x', the second is 'y'
        spots = [FlSpotModel(x=row[0], y=row[1]) for row in result.fetchall()]
        
        if not spots:
            return VizData(type="message", message="I found data, but no results matched your specific query.")
            
        # 4. Determine visualization type (a simple heuristic)
        # A real agent would have the LLM return this info
        viz_type = "profile" # Default to profile
        if "latitude" in sql_query.lower() or "longitude" in sql_query.lower():
            viz_type = "map"

        return VizData(type=viz_type, spots=spots)

    except Exception as e:
        print(f"Error during AI query: {e}")
        return VizData(type="message", message=f"An error occurred: {e}")

@app.get("/")
def read_root():
    return {"status": "ARGO AI Backend is running!"}