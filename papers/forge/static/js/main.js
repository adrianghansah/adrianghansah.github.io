// Play muted clips only while they are on screen, unless the visitor paused them.
const clips = document.querySelectorAll("video[data-autoplay]");
const pausedByObserver = new WeakSet();
const pausedByUser = new WeakSet();
const observer = new IntersectionObserver(
  (entries) => {
    for (const { target, isIntersecting } of entries) {
      if (isIntersecting) {
        if (!pausedByUser.has(target)) target.play().catch(() => {});
      } else if (!target.paused) {
        pausedByObserver.add(target);
        target.pause();
      }
    }
  },
  { threshold: 0.25 }
);
clips.forEach((v) => {
  v.addEventListener("pause", () => {
    if (pausedByObserver.has(v)) pausedByObserver.delete(v);
    else if (!v.ended) pausedByUser.add(v);
  });
  v.addEventListener("play", () => pausedByUser.delete(v));
  observer.observe(v);
});

document.querySelectorAll(".bibtex .copy").forEach((button) => {
  button.addEventListener("click", async () => {
    const text = button.parentElement.querySelector("code").innerText;
    await navigator.clipboard.writeText(text);
    button.textContent = "Copied";
    setTimeout(() => (button.textContent = "Copy"), 1500);
  });
});
