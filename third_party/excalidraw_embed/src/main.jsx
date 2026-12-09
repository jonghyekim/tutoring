import React, { useEffect, useMemo, useRef, useState } from "react";
import { createRoot } from "react-dom/client";
import { Excalidraw } from "@excalidraw/excalidraw";
import "@excalidraw/excalidraw/index.css";
import "./styles.css";

const canvasEvent = "tugether-canvas-change";
const noteEvent = "tugether-note-change";
const noteOrigin = { x: 120, y: 72 };

function initialCanvasId() {
  const query = new URLSearchParams(window.location.search).get("canvas");
  return query || "default";
}

window.setTugetherCanvasId = (canvasId) => {
  window.dispatchEvent(
    new CustomEvent(canvasEvent, { detail: String(canvasId || "default") }),
  );
};

window.setTugetherNote = (noteJson) => {
  try {
    const note = typeof noteJson === "string" ? JSON.parse(noteJson) : noteJson;
    // Keep the latest note outside React as well. Native WebViews can call this
    // immediately after the document loads, before React's effect listener has
    // been registered.
    window.__tugetherNote = note;
    window.dispatchEvent(new CustomEvent(noteEvent, { detail: note }));
  } catch (_) {
    // Flutter shows its own load error before opening this canvas.
  }
};

function loadScene(canvasId) {
  try {
    const raw = localStorage.getItem(`tugether-excalidraw:${canvasId}`);
    return raw ? JSON.parse(raw) : null;
  } catch (_) {
    return null;
  }
}

function App() {
  const [canvasId, setCanvasId] = useState(initialCanvasId);
  const [note, setNote] = useState(() => window.__tugetherNote || null);
  const saveTimer = useRef(null);
  const savedScene = useMemo(() => loadScene(canvasId), [canvasId]);
  const initialData = useMemo(
    () => ({
      ...(savedScene || {}),
      appState: {
        ...(savedScene?.appState || {}),
        viewBackgroundColor: "transparent",
      },
    }),
    [savedScene],
  );
  const [viewport, setViewport] = useState(() => ({
    scrollX: savedScene?.appState?.scrollX || 0,
    scrollY: savedScene?.appState?.scrollY || 0,
    zoom: savedScene?.appState?.zoom?.value || 1,
  }));

  useEffect(() => {
    const changeCanvas = (event) => setCanvasId(event.detail);
    window.addEventListener(canvasEvent, changeCanvas);
    return () => window.removeEventListener(canvasEvent, changeCanvas);
  }, []);

  useEffect(() => {
    const changeNote = (event) => setNote(event.detail);
    const receiveNote = (event) => {
      try {
        const message =
          typeof event.data === "string" ? JSON.parse(event.data) : event.data;
        if (message?.type === "tugether-note") {
          window.setTugetherNote(message.payload);
        }
      } catch (_) {
        // Ignore unrelated window messages.
      }
    };
    window.addEventListener(noteEvent, changeNote);
    window.addEventListener("message", receiveNote);
    // Recover a note delivered in the small gap between page load and this
    // listener being attached.
    if (window.__tugetherNote) setNote(window.__tugetherNote);
    return () => {
      window.removeEventListener(noteEvent, changeNote);
      window.removeEventListener("message", receiveNote);
    };
  }, []);

  useEffect(
    () => () => {
      if (saveTimer.current) window.clearTimeout(saveTimer.current);
    },
    [],
  );

  const saveScene = (elements, appState, files) => {
    const nextViewport = {
      scrollX: appState.scrollX,
      scrollY: appState.scrollY,
      zoom: appState.zoom?.value || 1,
    };
    setViewport((current) =>
      current.scrollX === nextViewport.scrollX &&
      current.scrollY === nextViewport.scrollY &&
      current.zoom === nextViewport.zoom
        ? current
        : nextViewport,
    );
    if (saveTimer.current) window.clearTimeout(saveTimer.current);
    saveTimer.current = window.setTimeout(() => {
      try {
        localStorage.setItem(
          `tugether-excalidraw:${canvasId}`,
          JSON.stringify({
            elements,
            files,
            appState: {
              viewBackgroundColor: appState.viewBackgroundColor,
              gridSize: appState.gridSize,
              gridStep: appState.gridStep,
              gridModeEnabled: appState.gridModeEnabled,
              zenModeEnabled: appState.zenModeEnabled,
              scrollX: appState.scrollX,
              scrollY: appState.scrollY,
              zoom: appState.zoom,
            },
          }),
        );
      } catch (_) {
        // Excalidraw remains usable even when browser storage is unavailable.
      }
    }, 250);
  };

  const noteTransform = {
    transform: `translate3d(${(noteOrigin.x + viewport.scrollX) * viewport.zoom}px, ${(noteOrigin.y + viewport.scrollY) * viewport.zoom}px, 0) scale(${viewport.zoom})`,
  };

  return (
    <main>
      {note && <NotePage note={note} style={noteTransform} />}
      <div className="canvas-layer">
        <Excalidraw
          key={canvasId}
          initialData={initialData}
          langCode="ko-KR"
          onChange={saveScene}
          UIOptions={{ canvasActions: { changeViewBackgroundColor: false } }}
        />
      </div>
    </main>
  );
}

function NotePage({ note, style }) {
  return (
    <article className="note-page" style={style} aria-hidden="true">
      <p className="note-week">W{String(note.week || 0).padStart(2, "0")}</p>
      <h1>{note.title}</h1>
      {note.summary && <p className="note-summary">{note.summary}</p>}
      <div className="note-divider" />
      {(note.blocks || []).map((block, index) => (
        <NoteBlock key={index} block={block} />
      ))}
    </article>
  );
}

function NoteBlock({ block }) {
  switch (block.type) {
    case "heading":
      return <h2 className="block-heading block-heading-large">{block.content}</h2>;
    case "heading2":
      return <h2 className="block-heading">{block.content}</h2>;
    case "heading3":
      return <h3>{block.content}</h3>;
    case "code":
      return (
        <section className="block-code">
          {block.language && <span>{block.language}</span>}
          <pre>{block.content}</pre>
        </section>
      );
    case "quote":
      return <blockquote>{block.content}</blockquote>;
    case "callout":
      return <aside className="block-callout">{block.content}</aside>;
    case "image":
      return <img className="block-image" src={block.content} alt="노트 이미지" />;
    case "quiz":
      return <aside className="block-quiz">✏️ 노트 속 퀴즈</aside>;
    default:
      return <p className="block-paragraph">{block.content}</p>;
  }
}

createRoot(document.getElementById("root")).render(<App />);
