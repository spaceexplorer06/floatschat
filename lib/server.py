import uvicorn
import xarray as xr
import numpy as np
from fastapi import FastAPI
from pydantic import BaseModel, Field
from typing import List, Optional, Tuple

# --- Configuration ---
# Set the path to your NetCDF data file or directory
# For Argo data, you might use a wildcard '*' to open many files as one dataset
# e.g., "data/argo_profiles_*.nc"
DATA_FILE_PATH = "path/to/your/data.nc" 
# ---------------------

app = FastAPI()

# Pydantic model for incoming requests
# This MUST match the FunctionDeclaration in your Flutter app
class DataQuery(BaseModel):
    variable: str
    lat_range: Optional[Tuple[float, float]] = Field(default=(-90.0, 90.0))
    lon_range: Optional[Tuple[float, float]] = Field(default=(0.0, 360.0))
    depth_range: Optional[Tuple[float, float]] = Field(default=(0.0, 2000.0))

@app.post("/query_data")
async def query_data(query: DataQuery):
    """
    This endpoint receives a structured query, processes data using xarray,
    and returns a simple JSON response for the Flutter app to plot.
    """
    print(f"Received query: {query.model_dump_json()}")

    try:
        # --- Real Data Processing Logic ---
        # In a real app, you would uncomment this.
        # For this example, we will use MOCKED data.
        
        # with xr.open_dataset(DATA_FILE_PATH, decode_times=False) as ds:
        #     # 1. Select the data based on the query
        #     # Note: Your dimension names ('PRES', 'LATITUDE', 'LONGITUDE')
        #     # MUST match those in your NetCDF file.
        #     data_slice = ds[query.variable].sel(
        #         LATITUDE=slice(query.lat_range[0], query.lat_range[1]),
        #         LONGITUDE=slice(query.lon_range[0], query.lon_range[1]),
        #         PRES=slice(query.depth_range[0], query.depth_range[1])
        #     )
            
        #     # 2. Aggregate or process the data
        #     # Here, we just take the mean over lat/lon to get a vertical profile
        #     # .mean() skips NaN values by default
        #     profile = data_slice.mean(dim=['LATITUDE', 'LONGITUDE'], skipna=True)
            
        #     # 3. Format for plotting
        #     # We need a list of [x, y] points.
        #     # x = depth (PRES), y = variable (TEMP/PSAL)
        #     chart_data = []
        #     for depth, value in zip(profile['PRES'].values, profile.values):
        #         if not np.isnan(value):
        #             chart_data.append({"x": float(depth), "y": float(value)})

        #     summary = (
        #         f"Found {len(chart_data)} data points for {query.variable} "
        #         f"between {query.depth_range[0]}m and {query.depth_range[1]}m."
        #     )
            
        #     if not chart_data:
        #         return {"summary": "No data found for the specified criteria.", "chartData": []}
                
        #     return {"summary": summary, "chartData": chart_data}

        # --- Mocked Data for Demonstration ---
        # If you don't have a data file, this will return a fake profile.
        print("Using mocked data for demonstration.")
        
        # Generate a fake depth profile
        mock_chart_data = []
        start_val = 20 if query.variable == "TEMP" else 35
        for depth in np.arange(query.depth_range[0], query.depth_range[1], 20):
            # Simulate value decreasing with depth
            value = start_val - (depth / 100) + (np.random.rand() - 0.5)
            mock_chart_data.append({"x": float(depth), "y": float(value)})
            
        summary = (
            f"Showing mocked profile for {query.variable} "
            f"from {query.depth_range[0]}m to {query.depth_range[1]}m."
        )
        return {"summary": summary, "chartData": mock_chart_data}

    except Exception as e:
        print(f"Error processing data: {e}")
        # Send a failure message back to the Flutter app
        return {
            "summary": f"An error occurred: {e}",
            "chartData": []
        }

if __name__ == "__main__":
    # This line allows you to run the script directly with `python data_backend.py`
    # But for development, `uvicorn data_backend:app --reload` is better.
    uvicorn.run(app, host="0.0.0.0", port=8000)
