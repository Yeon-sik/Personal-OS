import { localStorageAdapter, normalizeSnapshot, STORAGE_KEY, type LocalDataSnapshot, type StorageAdapter } from "@personal-os/data/storage";
import { isTauriRuntime } from "./capabilities";

interface Checkpoint {
  version: 2;
  revision: number;
  snapshot: LocalDataSnapshot;
}

async function invokeSnapshot<T>(command: string, args?: Record<string, unknown>): Promise<T> {
  const { invoke } = await import("@tauri-apps/api/core");
  try {
    return await invoke<T>(command, args);
  } catch (error) {
    // Tauri rejects Rust Result::Err(String) with a string. The UI reads Error.message.
    if (typeof error === "string") throw new Error(error);
    throw error;
  }
}

function readNative() {
  return invokeSnapshot<Checkpoint | null>("load_local_snapshot");
}

function mirror(snapshot: LocalDataSnapshot) {
  try { window.localStorage.setItem(STORAGE_KEY, JSON.stringify({ version: 2, snapshot })); }
  catch { /* Native storage also works when the WebView quota is exhausted. */ }
}

export class NativeSnapshotStorage implements StorageAdapter {
  private revision: number | undefined;

  private restore(checkpoint: Checkpoint) {
    const snapshot = normalizeSnapshot(checkpoint.snapshot);
    this.revision = checkpoint.revision;
    mirror(snapshot);
    return snapshot;
  }

  async load(): Promise<LocalDataSnapshot> {
    const checkpoint = await readNative();
    if (checkpoint) return this.restore(checkpoint);
    const legacy = await localStorageAdapter.load();
    this.revision = 0;
    try {
      await this.save(legacy);
    } catch (error) {
      // Another window may have finished migrating the same installation first.
      const migrated = await readNative();
      if (migrated) return this.restore(migrated);
      throw error;
    }
    return legacy;
  }

  async save(snapshot: LocalDataSnapshot): Promise<void> {
    if (this.revision === undefined) throw new Error("저장된 기록을 먼저 불러와 주세요.");
    this.revision = await invokeSnapshot<number>("save_local_snapshot", { expectedRevision: this.revision, snapshot });
    mirror(snapshot);
  }
}

const nativeStorage = new NativeSnapshotStorage();
export function deviceStorage(): StorageAdapter {
  return isTauriRuntime() ? nativeStorage : localStorageAdapter;
}
