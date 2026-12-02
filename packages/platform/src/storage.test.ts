import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { STORAGE_KEY } from "@personal-os/data/storage";
import { makeNote, makeSnapshot, makeTask } from "@personal-os/data/testing";
import { NativeSnapshotStorage } from "./storage";

const invoke = vi.hoisted(() => vi.fn());
vi.mock("@tauri-apps/api/core", () => ({ invoke }));
let values: Map<string, string>;
beforeEach(() => {
  values = new Map();
  invoke.mockReset();
  vi.stubGlobal("window", { localStorage: {
    getItem: (key: string) => values.get(key) ?? null,
    setItem: (key: string, value: string) => { values.set(key, value); },
  } });
});
afterEach(() => vi.unstubAllGlobals());

it("imports the previous web envelope including IDs and leaves the original readable", async () => {
  const previous = makeSnapshot({ notes: [makeNote()], tasks: [makeTask()] });
  values.set(STORAGE_KEY, JSON.stringify({ version: 2, snapshot: previous }));
  invoke.mockResolvedValueOnce(null).mockResolvedValueOnce(1);
  const storage = new NativeSnapshotStorage();
  const snapshot = await storage.load();
  expect(invoke).toHaveBeenLastCalledWith("save_local_snapshot", { expectedRevision: 0, snapshot });
  expect(snapshot.notes[0].id).toBe(previous.notes[0].id);
  expect(snapshot.tasks[0].id).toBe(previous.tasks[0].id);
  expect(JSON.parse(values.get(STORAGE_KEY)!).snapshot).toEqual(snapshot);
});

it("recovers from a stale WebView on restart and surfaces native write conflicts", async () => {
  const native = makeSnapshot({ notes: [makeNote({ content: "saved before termination" })] });
  values.set(STORAGE_KEY, JSON.stringify({ version: 2, snapshot: makeSnapshot() }));
  invoke.mockResolvedValueOnce({ version: 2, revision: 8, snapshot: native });
  const storage = new NativeSnapshotStorage();
  const recovered = await storage.load();
  expect(recovered.notes[0].content).toBe("saved before termination");
  invoke.mockRejectedValueOnce(new Error("stale writer"));
  await expect(storage.save(makeSnapshot())).rejects.toThrow("stale writer");
  expect(invoke).toHaveBeenLastCalledWith("save_local_snapshot", { expectedRevision: 8, snapshot: makeSnapshot() });
  expect(JSON.parse(values.get(STORAGE_KEY)!).snapshot.notes).toEqual(recovered.notes);
});
