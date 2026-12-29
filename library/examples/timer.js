// Shared browser and Qt Quick model. Pass a time in milliseconds to make
// transitions deterministic. A late tick catches up to the deadline.
function initial(text) {
    const input = String(text).trim();
    const valid = /^\d{1,3}$/.test(input) && Number(input) >= 1 && Number(input) <= 180;
    const total = valid ? Number(input) * 60000 : 0;
    return { phase: valid ? "Ready" : "Set minutes", total, left: total, deadline: 0 };
}

function tick(state, now) {
    if (state.phase !== "Running") return state;
    const left = Math.max(0, Math.min(state.left, state.deadline - now));
    return { phase: left ? "Running" : "Complete", total: state.total, left,
             deadline: left ? state.deadline : 0 };
}

function toggle(state, now) {
    if (!state.total) return state;
    if (state.phase === "Running") {
        const fresh = tick(state, now);
        if (!fresh.left) return fresh;
        return { phase: "Paused", total: fresh.total, left: fresh.left, deadline: 0 };
    }
    const left = state.left || state.total;
    return { phase: "Running", total: state.total, left, deadline: now + left };
}

function label(state) {
    if (state.phase === "Running") return "Pause";
    if (state.phase === "Paused") return "Resume";
    if (state.phase === "Complete") return "Start again";
    return "Start";
}

function progress(state) {
    if (!state.total) return 0;
    // A partially elapsed last second must not read as complete.
    return state.left ? Math.floor((state.total - state.left) * 100 / state.total) : 100;
}

function display(state) {
    if (!state.total) return "––:––";
    const seconds = Math.ceil(state.left / 1000);
    return String(Math.floor(seconds / 60)).padStart(2, "0") + ":" + String(seconds % 60).padStart(2, "0");
}
