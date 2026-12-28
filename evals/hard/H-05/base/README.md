# Recipes

A SwiftUI app that keeps a family's recipes and works offline. The server shares them between devices.

- Views show what a model gives them. Models ask `RecipeRepository`.
- `RecipeRepository` is the only code that talks to the file store and the server.
- Families have up to 20,000 recipes. A cookbook file is up to 60 MB.
