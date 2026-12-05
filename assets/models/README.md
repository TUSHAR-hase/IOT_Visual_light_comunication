# TFLite Model Directory

Place your TensorFlow Lite model file (`.tflite`) in this directory for AI-powered LED detection.

## Model Requirements

- **Input**: Single image frame (e.g., 224x224x3 RGB)
- **Output**: Classification probabilities for LED states:
  - Index 0: No LED detected
  - Index 1: LED is OFF
  - Index 2: LED is ON

## Usage

1. Train or obtain a TFLite model for LED state classification.
2. Rename the file to `led_detector.tflite`.
3. Place it in this `assets/models/` directory.
4. In the app, go to **Settings** and switch to **AI Model** detection mode.

## Alternative

You can also enter a URL in the app settings to download a model at runtime.
The model will be saved to the app's local storage.

## Default Mode

The app works **out of the box** without any model file using built-in
brightness thresholding detection. No model is required for basic operation.
