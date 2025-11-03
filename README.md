# Flutter Ocean Data AI Project 

This project provides the starter code for building a Flutter application that uses the Gemini AI to query and visualize oceanographic NetCDF data.

This is a 3-component system:

Flutter App (ocean_app_ui.dart): The user interface.

Python Backend (data_backend.py): The data processing engine.

Gemini API: The natural language translator.

1. Python Backend Setup (The "Engine")

This server is responsible for reading your large NetCDF (e.g., Argo) files and exposing a simple API for your Flutter app.

Prerequisites

Python 3.8+

Your Argo NetCDF data files (e.g., saved in a folder named /data)

Installation

Create a virtual environment:

python -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate


Install required libraries:

pip install "fastapi[all]" uvicorn xarray netcdf4


fastapi: The web server framework.

uvicorn: The server process manager.

xarray: The core library for reading and processing NetCDF files.

netcdf4: The underlying engine for xarray to read .nc files.

Running the Server

Save the code from data_backend.py.

Run the server from your terminal:

uvicorn data_backend:app --reload --host 0.0.0.0 --port 8000


This will make your backend available at http://YOUR_LOCAL_IP:8000. Your Flutter app (running on your phone or emulator) will connect to this address.

2. Flutter App Setup (The "UI")

This app provides the chat interface and the data visualization.

Installation

Add dependencies to your pubspec.yaml:

dependencies:
  flutter:
    sdk: flutter
  google_generative_ai: ^0.5.0 # Check for the latest version
  http: ^1.2.0                # For calling your backend
  fl_chart: ^0.68.0             # For plotting data
  # Add any other state management (provider, riverpod) as needed


Run flutter pub get.

Configuration

Find your computer's IP address:

On macOS/Linux: ifconfig | grep "inet "

On Windows: ipconfig

You are looking for an address like 192.168.1.10. localhost or 127.0.0.1 will NOT work from the Flutter emulator/device.

Update ocean_app_ui.dart:

Set your _geminiApiKey at the top of the file.

Set the _backendApiUrl to point to your computer's IP and port (e.g., http://192.168.1.10:8000/query_data).

Run the app:

flutter run


How to Use

Start your Python backend server.

Run your Flutter app.

Type a query like: "Show me temperature from 10 to 50 meters" or "What's the salinity in the North Atlantic?"

The app will:
a.  Send the text to Gemini.
b.  Get a structured JSON request back from Gemini.
c.  Send that JSON to your Python backend.
d.  Receive plotting data from the backend.
e.  Display the chart.
