// Recipe inspector UI, localStorage persistence, and JSON export for Three.js Forge Studio.

export function bindRecipeInspector(state, onRebuild) {
  const box = document.querySelector("#settings");
  const resetBtn = document.querySelector("#btn-reset-recipe");
  const saveBtn = document.querySelector("#btn-save-recipe");

  function render() {
    box.replaceChildren();
    const keys = Object.keys(state.recipe);
    if (state.mode !== "model" || keys.length === 0) {
      box.innerHTML = "<small>No live recipe parameters for this item.</small>";
      return;
    }
    for (const key of keys) {
      const val = state.recipe[key];
      if (typeof val !== "number" && (typeof val !== "string" || !/^#[0-9a-f]{6}$/i.test(val))) continue;
      const row = document.createElement("label");
      row.textContent = key;
      const input = document.createElement("input");
      if (typeof val === "string") {
        input.type = "color";
        input.value = val;
      } else {
        input.type = "range";
        const base = Math.abs(state.defaultRecipe[key] ?? val) || 1;
        input.min = String(Number((base * 0.5).toFixed(2)));
        input.max = String(Number((base * 1.6).toFixed(2)));
        input.step = "0.01";
        input.value = String(val);
      }
      input.oninput = () => {
        state.recipe[key] = input.type === "range" ? Number(input.value) : input.value;
        try {
          localStorage.setItem(`forge.${state.activeId}`, JSON.stringify(state.recipe));
        } catch (err) {
          console.warn(`Unable to persist recipe in localStorage: ${err.message}`);
        }
        onRebuild(state.activeId, true);
      };
      row.append(input);
      box.append(row);
    }
  }

  resetBtn.onclick = () => {
    try {
      localStorage.removeItem(`forge.${state.activeId}`);
    } catch (err) {
      console.warn(`Unable to clear stored recipe: ${err.message}`);
    }
    if (state.mode === "model") onRebuild(state.activeId, false);
  };

  saveBtn.onclick = () => {
    const a = document.createElement("a");
    a.href = URL.createObjectURL(new Blob([JSON.stringify(state.recipe, null, 2)], { type: "application/json" }));
    a.download = `${state.activeId || "recipe"}.json`;
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 1500);
  };

  return { render };
}
