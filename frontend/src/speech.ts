// Nói thay vì gõ (30/11, SV yêu cầu – phần thêm ngoài đề cương).
// - Web (Chrome / Edge / Cốc Cốc): Web Speech API có sẵn trong trình duyệt, không cần cài gì. Firefox không có → ẩn nút mic.
// - App Android: WebView không có Web Speech API → dùng bộ nhận dạng giọng nói của Android qua plugin
//   @capacitor-community/speech-recognition (xin quyền micro khi bấm lần đầu).
// Chữ nhận được chỉ điền vào ô nhập, KHÔNG tự gửi – người dùng xem lại (tên bệnh, tên thuốc dễ bị nghe nhầm).
import { useCallback, useEffect, useRef, useState } from "react";
import { SpeechRecognition as NativeSpeech } from "@capacitor-community/speech-recognition";
import { isNativeApp } from "./api";

const LANG = "vi-VN";

// Kiểu tối thiểu của Web Speech API (TypeScript chưa có sẵn)
interface WebRecognition {
  lang: string;
  interimResults: boolean;
  continuous: boolean;
  onresult: ((e: { results: ArrayLike<ArrayLike<{ transcript: string }>> }) => void) | null;
  onerror: ((e: { error: string }) => void) | null;
  onend: (() => void) | null;
  start(): void;
  stop(): void;
}
type WebRecognitionCtor = new () => WebRecognition;

function webCtor(): WebRecognitionCtor | undefined {
  const w = window as unknown as { SpeechRecognition?: WebRecognitionCtor; webkitSpeechRecognition?: WebRecognitionCtor };
  return w.SpeechRecognition ?? w.webkitSpeechRecognition;
}

const ERRORS: Record<string, string> = {
  "not-allowed": "Chưa cho phép dùng micro. Bấm biểu tượng ổ khoá trên thanh địa chỉ → cho phép Micro.",
  "service-not-allowed": "Trình duyệt không cho dùng nhận dạng giọng nói trên trang này.",
  "audio-capture": "Không tìm thấy micro.",
  network: "Mất kết nối mạng – nhận dạng giọng nói cần Internet.",
};

/** onText(chữ đã nghe được – cả câu tính từ lúc bấm mic) được gọi liên tục khi đang nói. */
export function useSpeechInput(onText: (text: string) => void) {
  const [supported, setSupported] = useState(() => !isNativeApp && !!webCtor());
  const [listening, setListening] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const web = useRef<WebRecognition | null>(null);
  const onTextRef = useRef(onText);
  onTextRef.current = onText;

  useEffect(() => {
    if (!isNativeApp) return;
    NativeSpeech.available().then((r) => setSupported(r.available)).catch(() => setSupported(false));
    const subs = [
      NativeSpeech.addListener("partialResults", (d) => d.matches?.[0] && onTextRef.current(d.matches[0])),
      NativeSpeech.addListener("listeningState", (d) => setListening(d.status === "started")),
    ];
    return () => {
      subs.forEach((s) => s.then((h) => h.remove()));
      NativeSpeech.stop().catch(() => undefined);
    };
  }, []);

  useEffect(() => () => web.current?.stop(), []);

  const start = useCallback(async () => {
    setError(null);
    if (isNativeApp) {
      try {
        let perm = await NativeSpeech.checkPermissions();
        if (perm.speechRecognition !== "granted") perm = await NativeSpeech.requestPermissions();
        if (perm.speechRecognition !== "granted") {
          setError("Chưa cho phép dùng micro. Vào Cài đặt → Ứng dụng → Tra cứu y tế → Quyền → Micro.");
          return;
        }
        setListening(true);
        await NativeSpeech.start({ language: LANG, partialResults: true, popup: false, maxResults: 1 });
      } catch (e) {
        setListening(false);
        setError(`Không nhận dạng được giọng nói (${e instanceof Error ? e.message : String(e)}).`);
      }
      return;
    }
    const Ctor = webCtor();
    if (!Ctor) return;
    const rec = new Ctor();
    rec.lang = LANG;
    rec.interimResults = true; // chữ hiện dần trong lúc nói
    rec.continuous = false; // ngừng nói thì tự dừng
    rec.onresult = (e) => {
      const text = Array.from(e.results, (r) => r[0].transcript).join("");
      onTextRef.current(text);
    };
    rec.onerror = (e) => {
      if (e.error !== "no-speech" && e.error !== "aborted") setError(ERRORS[e.error] ?? `Lỗi nhận dạng giọng nói: ${e.error}`);
    };
    rec.onend = () => setListening(false);
    web.current = rec;
    setListening(true);
    rec.start();
  }, []);

  const stop = useCallback(() => {
    if (isNativeApp) NativeSpeech.stop().catch(() => undefined);
    else web.current?.stop();
    setListening(false);
  }, []);

  return { supported, listening, error, start, stop, toggle: listening ? stop : start };
}
