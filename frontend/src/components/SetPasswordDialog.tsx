import { useEffect, useRef, useState, type FormEvent } from "react";
import { api } from "../api";
import { useAuth } from "../auth";
import type { User } from "../types";
import { ErrorNote } from "./ui";

// Tài khoản tạo bằng Google đặt thêm mật khẩu → đăng nhập được trong app Android bằng email/mật khẩu
// (Google chặn đăng nhập trong WebView của app).

const input =
  "w-full rounded-full border border-line bg-paper px-[18px] py-3 text-[15px] text-ink placeholder:text-muted focus:border-pine focus:outline-none";
const pillDark = "w-full rounded-full border border-ink bg-ink px-[18px] py-3 text-[15px] font-semibold text-surface hover:opacity-90 disabled:opacity-60";

export function SetPasswordDialog({ open, onClose }: { open: boolean; onClose: () => void }) {
  const { user, updateUser } = useAuth();
  const ref = useRef<HTMLDialogElement>(null);
  const [password, setPassword] = useState("");
  const [again, setAgain] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [done, setDone] = useState(false);

  useEffect(() => {
    const dlg = ref.current;
    if (!dlg) return;
    if (open && !dlg.open) {
      setPassword("");
      setAgain("");
      setError(null);
      setDone(false);
      dlg.showModal();
    } else if (!open && dlg.open) dlg.close();
  }, [open]);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (password !== again) {
      setError("Hai lần nhập mật khẩu không khớp.");
      return;
    }
    setBusy(true);
    setError(null);
    try {
      updateUser(await api<User>("/auth/set-password", { body: { password } }));
      setDone(true);
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  };

  return (
    <dialog
      ref={ref}
      onClose={onClose}
      aria-labelledby="set-password-title"
      className="m-auto w-[min(440px,calc(100%-32px))] rounded-[18px] bg-surface p-0 text-ink shadow-2xl"
    >
      <div className="relative flex flex-col gap-3 px-9 pb-8 pt-8 max-sm:px-5">
        <button type="button" onClick={onClose} aria-label="Đóng" className="absolute right-3.5 top-3.5 text-xl leading-none text-muted">
          ×
        </button>
        <h2 id="set-password-title" className="text-center text-2xl font-semibold tracking-tight">
          Đặt mật khẩu
        </h2>
        {done ? (
          <>
            <p className="text-center text-sm text-balance">
              Đã đặt mật khẩu. Trong ứng dụng Android, đăng nhập bằng email <b className="break-all">{user?.email}</b> và mật khẩu
              vừa đặt. Trên web vẫn dùng được nút Google như trước.
            </p>
            <button type="button" onClick={onClose} className={pillDark}>
              Xong
            </button>
          </>
        ) : (
          <form onSubmit={submit} className="flex flex-col gap-3">
            <p className="mb-1 text-center text-sm text-balance text-muted">
              Tài khoản này đăng nhập bằng Google. Đặt thêm mật khẩu để đăng nhập trong ứng dụng Android bằng email và mật khẩu.
            </p>
            <input
              type="password"
              required
              minLength={8}
              autoComplete="new-password"
              aria-label="Mật khẩu mới"
              placeholder="Mật khẩu (ít nhất 8 ký tự)"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              className={input}
              autoFocus
            />
            <input
              type="password"
              required
              minLength={8}
              autoComplete="new-password"
              aria-label="Nhập lại mật khẩu"
              placeholder="Nhập lại mật khẩu"
              value={again}
              onChange={(e) => setAgain(e.target.value)}
              className={input}
            />
            {error && <ErrorNote>{error}</ErrorNote>}
            <button type="submit" disabled={busy} className={pillDark}>
              {busy ? "Đang lưu…" : "Đặt mật khẩu"}
            </button>
          </form>
        )}
      </div>
    </dialog>
  );
}
