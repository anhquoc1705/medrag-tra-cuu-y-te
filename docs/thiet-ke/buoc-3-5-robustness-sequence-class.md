# ICONIX – Bước 3–5: Robustness, Sequence, Class

Lập từ code hiện tại (kỹ nghệ ngược), ngày 01/12/2026. Vẽ cho 4 use case chính: **UC01** (lõi hệ thống), **UC04** (tài khoản), **UC06 + UC07** (lịch sử), **UC11** (quản trị). Các use case còn lại có cấu trúc tương tự (màn hình → API → kiểm tra quyền → đọc/ghi bảng) nên chỉ đặc tả ở Bước 2.

| Sơ đồ | Tệp |
|---|---|
| Robustness | `03-robustness-UC01.drawio`, `03-robustness-UC04.drawio`, `03-robustness-UC06.drawio`, `03-robustness-UC11.drawio` |
| Sequence | `04-sequence-UC01.drawio` (tổng quát) + `04-sequence-UC01b.drawio` (xử lý trong `answer()` – tách ra 01/12 để in đủ cỡ chữ), `04-sequence-UC04.drawio`, `04-sequence-UC06.drawio`, `04-sequence-UC11.drawio` |
| Class | `05-class-thuc-the.drawio` (dữ liệu), `05-class-dich-vu.drawio` (xử lý) |

Quy ước: **Boundary** = màn hình giao diện hoặc cổng tới hệ thống ngoài (LLM, Google); **Control** = bước xử lý; **Entity** = lớp trong mô hình miền. Ở sơ đồ tuần tự, màn hình React và router API được tách thành hai đối tượng; mỗi `<<module>>` Python được vẽ như một lớp.

## 1. Bảng truy vết UC01 (đặc tả → robustness → sequence → code)

| Bước đặc tả | Control (robustness) | Thông điệp (sequence) | Code |
|---|---|---|---|
| 1 | – (Màn hình hỏi đáp) | `POST /chat` | `frontend/src/pages/ChatPage.tsx: send()` |
| 2 | Xác định người hỏi | `optional_user(token)` | `backend/app/auth.py: optional_user()` |
| 2 | Lấy cấu hình hiện hành | `run_chat()` → `answer(question, config)` | `chat_api.py: run_chat()`, `config.py: chat_config` |
| 3 | Dịch câu hỏi | `translate_query()` | `rag.py: translate_query()` |
| 3–4 | Kiểm tra đầu vào (G1) | `classify()`, `prompt_guard_score()`, `guard_input()`, `emergency_keywords()` | `guardrails.py` |
| 5 | Tìm kiếm lai | `search()`, `bm25_search()`, `vector_search()`, `rrf_fuse()` | `search.py` (RRF k = 10, trọng số vector 2) |
| 6 | Kiểm tra bằng chứng (G2) | `check_evidence(hits)` | `guardrails.py: check_evidence()` |
| 7 | Sinh câu trả lời | `generate(RAG_SYSTEM, …)` | `llm.py: generate()`, `prompts.py` |
| 8 | Kiểm tra chéo (G3) | `verify_answer()`, `extract_claims()`, `verifier_candidates()` | `guardrails.py: verify_answer()` |
| 8a | Kiểm tra chéo → Sinh câu trả lời (sinh lại) | `loop` + `REGENERATE_USER` | `rag.py: answer()` vòng `for attempt` |
| 9 | Ghi nhật ký | `log_chat(result, user_id)` | `db.py: log_chat()` |
| 9 | Lưu lượt hỏi đáp | tạo `Conversation`, thêm `Message` | `chat_api.py: chat()` |
| 10 | – (Màn hình hỏi đáp) | trả kết quả | `components/AnswerCard.tsx` |

## 2. Bảng truy vết UC04, UC06/07, UC11

| UC | Control | Code |
|---|---|---|
| UC04 | Kiểm tra email | `auth_api.py: check_email()` |
| UC04 | Đối chiếu mật khẩu | `auth.py: verify_password()` (scrypt) |
| UC04 | Xác minh mã Google | `auth.py: verify_google()` |
| UC04 | Tìm / tạo / liên kết tài khoản | `auth_api.py: google()` |
| UC04 | Kiểm tra trạng thái khoá | `auth_api.py: login()`, `google()` (`user.disabled`) |
| UC04 | Cấp token phiên, Xác định vai trò | `auth.py: create_token()`, `user_out()`, `is_admin()` |
| UC04 | Nạp lịch sử | `ChatPage.tsx` (useEffect theo `user`) → UC06 |
| UC06 | Xác thực phiên | `auth.py: require_user()` |
| UC06 | Lấy danh sách hội thoại | `conversations_api.py: list_conversations()` |
| UC06 | Kiểm tra quyền sở hữu | `conversations_api.py: _own()` |
| UC06 | Lấy các lượt hỏi đáp | `conversations_api.py: get_conversation()` |
| UC07 | Xoá hội thoại | `conversations_api.py: delete_conversation()` (Message xoá theo `ondelete=CASCADE`) |
| UC11 | Kiểm tra quyền quản trị | `auth.py: require_admin()` |
| UC11 | Lấy cấu hình hiện hành và mặc định | `settings_store.py: info()`, `current()` |
| UC11 | Kiểm tra giá trị hợp lệ | `settings_store.py: RuntimeSettings` (Pydantic, ví dụ ngưỡng 0–1, top-k 1–10) |
| UC11 | Lưu cấu hình, Khôi phục mặc định | `settings_store.py: save()`, `reset()` |
| UC11 | Áp dụng cấu hình | `settings_store.py: _apply()` |

## 3. Kiểm tra chéo giữa các sơ đồ (đã làm)

- Robustness: không có nối Tác nhân–Control/Entity, Boundary–Entity, Boundary–Boundary, Entity–Entity. Tác nhân phụ (Dịch vụ LLM, Google) chỉ nối với Boundary "Cổng …".
- Mọi bước của luồng chính và các luồng phụ quan trọng (UC01: 4a–4c, 6a, 8a; UC04: 1a, 3a, 4a; UC06: 3a; UC11: 3a, 5a) đều có trên robustness hoặc sequence.
- Mọi Entity trên robustness đều có trong mô hình miền (`01-mo-hinh-mien.drawio`) và có lớp tương ứng ở sơ đồ lớp thực thể (Người dùng → `User`, Hội thoại → `Conversation`, Lượt hỏi đáp → `Message`, Câu trả lời → `ChatResult`, Nguồn trích dẫn → `Source`, Kết quả kiểm soát an toàn → `GuardResult` + `InputVerdict`, Nhật ký hỏi đáp → `ChatLog`, Cấu hình hệ thống → `AppSetting` + `RuntimeSettings`, Đoạn văn bản → `Chunk`, Tài liệu → `Document`, Cơ quan ban hành → `Organization`, Chủ đề bệnh → `Topic`).
- Mọi thông điệp gửi tới một `<<module>>` trong 4 sơ đồ tuần tự đều là phương thức của lớp tương ứng trong `05-class-dich-vu.drawio`, và tên trùng tên hàm thật trong `backend/app/`.

## 4. Thay đổi so với mô hình miền ở Bước 1

- **Câu trả lời** không phải bảng riêng: là đối tượng `ChatResult` lưu dạng JSON trong `Message.result` (và gửi về giao diện). **Nguồn trích dẫn**, **Kết quả kiểm soát an toàn** là thành phần của nó.
- **Cấu hình hệ thống** gồm `AppSetting` (bản ghi trong CSDL) chứa `RuntimeSettings` (các giá trị).
- **Đoạn văn bản** lưu ở hai chỉ mục cùng mã `chunk_id`: Elasticsearch (văn bản, BM25) và Milvus (vector 1024 chiều) – vẽ thành một lớp `Chunk`.
- **Quản trị viên** không phải lớp riêng trong CSDL: là `User` có email nằm trong `ADMIN_EMAILS` (`is_admin()`).

## 5. Gợi ý trình bày trong báo cáo

- **Chương 2 (Khảo sát và phân tích):** tác nhân, sơ đồ use case, đặc tả UC (Bước 2), mô hình miền.
- **Chương 3 (Thiết kế):** robustness + sequence của UC01, UC04, UC06, UC11; sơ đồ lớp thực thể (thiết kế dữ liệu, PI 2.1) và lớp xử lý (kiến trúc, PI 2.2); kiến trúc tổng thể (`00-kien-truc-tong-the.drawio`).
- Câu trình bày quy trình: *"Đồ án phát triển theo hướng lặp; mô hình phân tích – thiết kế theo ICONIX được hoàn thiện song song với quá trình cài đặt và cập nhật theo hệ thống thực tế."*
- Hạn chế phát hiện khi phân tích: xem cuối `buoc-2-dac-ta-use-case.md`.
