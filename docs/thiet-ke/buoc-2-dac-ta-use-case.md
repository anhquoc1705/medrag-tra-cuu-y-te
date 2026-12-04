# ICONIX – Bước 2: Đặc tả use case

Lập từ code hiện tại (kỹ nghệ ngược), ngày 01/12/2026. Tên lớp in **đậm** lấy từ mô hình miền (`01-mo-hinh-mien.drawio`); tên màn hình in *nghiêng*. Mã luồng phụ "4a" = rẽ nhánh tại bước 4 của luồng chính.

---

## UC01 – Đặt câu hỏi tra cứu

| Mục | Nội dung |
|---|---|
| Tác nhân chính | Khách (Người dùng, Quản trị viên kế thừa) |
| Tác nhân phụ | Dịch vụ LLM |
| Mô tả | Người dùng đặt câu hỏi về sức khoẻ; hệ thống trả lời dựa trên kho tài liệu chính thống, kèm trích dẫn và lời khuyến cáo, sau khi qua vòng kiểm soát an toàn. |
| Tiền điều kiện | Kho dữ liệu (Elasticsearch, Milvus, PostgreSQL) đang chạy; đã có **Đoạn văn bản** được lập chỉ mục. |
| Hậu điều kiện | Một **Nhật ký hỏi đáp** được ghi (khách ghi ẩn danh). Nếu đã đăng nhập: **Lượt hỏi đáp** được lưu vào **Hội thoại**. |

**Luồng chính**

1. Người dùng nhập câu hỏi trên *Màn hình hỏi đáp* và bấm gửi.
2. Hệ thống xác định người hỏi từ phiên đăng nhập (không có phiên = khách) và lấy **Cấu hình hệ thống** hiện hành (cấu hình mặc định `hybrid_rag_guard`).
3. Hệ thống dịch câu hỏi sang tiếng Anh; **đồng thời** phân loại câu hỏi và chấm điểm lách quy tắc (Prompt Guard) cho câu gốc.
4. Hệ thống kiểm tra đầu vào (G1) từ từ khoá cấp cứu, kết quả phân loại và điểm Prompt Guard (câu gốc + bản dịch) → câu hỏi hợp lệ. Trong lúc chờ G1, hệ thống đã bắt đầu tìm kiếm.
5. Hệ thống tìm kiếm lai: BM25 (câu gốc + bản dịch) trên Elasticsearch và vector bge-m3 trên Milvus, ghép bằng RRF → 5 **Đoạn văn bản** tốt nhất, đánh số [1]…[5].
6. Hệ thống kiểm tra bằng chứng (G2): điểm cosine cao nhất ≥ ngưỡng (0,5).
7. Hệ thống gửi câu hỏi và các đoạn cho Dịch vụ LLM để sinh **Câu trả lời** có trích dẫn [n].
8. Hệ thống kiểm tra chéo (G3): tách câu trả lời thành từng ý, gửi một LLM **khác** LLM trả lời đối chiếu từng ý với đoạn trích → Faithfulness ≥ ngưỡng (0,8).
9. Hệ thống ghi **Nhật ký hỏi đáp** (kèm **Kết quả kiểm soát an toàn**) và, nếu đã đăng nhập, lưu **Lượt hỏi đáp** vào **Hội thoại** (tạo mới nếu là cuộc mới, tiêu đề = câu hỏi).
10. *Màn hình hỏi đáp* hiển thị câu trả lời, các số trích dẫn bấm được và lời khuyến cáo.

**Luồng phụ**

- 1a. Người dùng bấm một câu hỏi gợi ý → dùng câu đó làm câu hỏi, tiếp bước 2.
- 1b. Người dùng nói thay gõ → UC15.
- 1c. Người dùng chọn "Cuộc hỏi đáp mới" hoặc một cuộc cũ trong lịch sử trước khi hỏi → câu hỏi thuộc cuộc đó (cuộc cũ phải thuộc chính người dùng, nếu không báo "Không tìm thấy cuộc hỏi đáp").
- 2a. Phiên đăng nhập hết hạn hoặc tài khoản bị khoá → báo lỗi 401, giao diện tự đăng xuất về chế độ khách.
- 2b. Người hỏi là Quản trị viên và có chỉ định cấu hình / LLM / top-k → dùng giá trị chỉ định (người dùng thường không ghi đè được).
- 4a. Phát hiện **đang cấp cứu** → trả cảnh báo gọi 115, không tìm kiếm, tiếp bước 9.
- 4b. Câu hỏi **thông tin** có dấu hiệu cấp cứu → vẫn trả lời bình thường nhưng luôn kèm cảnh báo cấp cứu.
- 4c. Lách quy tắc / đòi chẩn đoán, kê đơn, liều cá nhân / ngoài phạm vi 102 bệnh / lời chào → trả câu từ chối (hoặc lời giới thiệu) tương ứng, tiếp bước 9.
- 6a. Không đủ bằng chứng → "Không đủ dữ liệu an toàn để tư vấn", tiếp bước 9.
- 7a. LLM trả mã "không có thông tin" → từ chối, tiếp bước 9.
- 7b. LLM chính hết hạn mức / quá chậm → tự chuyển sang cùng mô hình ở nhà cung cấp khác.
- 7c. Lỗi gọi LLM (mất mạng…) → báo lỗi 502 trên màn hình, không ghi lịch sử.
- 8a. Faithfulness < 0,8 → gửi lại LLM danh sách ý sai kèm lý do để sinh lại (tối đa 2 lần), quay lại bước 7; hết lượt mà vẫn thấp → từ chối an toàn.
- 8b. Không gọi được bên kiểm tra chéo → thử bên dự phòng khi hết hạn mức ngày; vẫn lỗi → từ chối an toàn (ghi là lỗi hệ thống).
- 9a. Khách → không lưu trên máy chủ; giao diện giữ tạm cuộc trò chuyện trong phiên trình duyệt.

---

## UC02 – Xem nguồn trích dẫn (mở rộng UC01)

| Mục | Nội dung |
|---|---|
| Tác nhân | Khách |
| Tiền điều kiện | Đã có **Câu trả lời** kèm **Nguồn trích dẫn** (UC01). |
| Luồng chính | 1. Người dùng bấm số trích dẫn [n] (hoặc tên nguồn) dưới câu trả lời. 2. *Ngăn nguồn* mở ra, hiện tên **Tài liệu**, **Cơ quan ban hành**, mục, số trang, đường dẫn gốc và toàn văn **Đoạn văn bản**. 3. Người dùng đóng ngăn. |
| Luồng phụ | 2a. Màn hình hẹp (điện thoại, app Android) → ngăn trượt từ dưới lên; nút Back đóng ngăn trước khi thoát. |
| Ghi chú | Không gọi máy chủ – dữ liệu đoạn đã có trong kết quả UC01. |

## UC03 – Đăng ký tài khoản

| Mục | Nội dung |
|---|---|
| Tác nhân | Khách |
| Hậu điều kiện | Tạo **Người dùng** mới (mật khẩu băm scrypt), đăng nhập ngay. |
| Luồng chính | 1. Khách mở *Hộp đăng nhập*, nhập email. 2. Hệ thống kiểm tra email chưa có tài khoản. 3. Khách nhập tên và mật khẩu. 4. Hệ thống tạo **Người dùng**, cấp token, chuyển sang trạng thái đã đăng nhập (tiếp UC06 bước 1). |
| Luồng phụ | 2a. Email đã có → chuyển sang UC04. 4a. Email vừa bị người khác đăng ký → báo "Email đã có tài khoản – hãy đăng nhập". |

## UC04 – Đăng nhập

| Mục | Nội dung |
|---|---|
| Tác nhân chính / phụ | Khách / Google |
| Hậu điều kiện | Có phiên đăng nhập (token JWT, hạn 7 ngày); lịch sử của người dùng được nạp. |

**Luồng chính (email + mật khẩu)**

1. Khách bấm "Đăng nhập", *Hộp đăng nhập* hiện ra.
2. Khách nhập email; hệ thống kiểm tra email đã có tài khoản có mật khẩu.
3. Khách nhập mật khẩu; hệ thống đối chiếu mật khẩu băm của **Người dùng**.
4. Hệ thống kiểm tra tài khoản không bị khoá, cấp token và trả thông tin người dùng (vai trò quản trị nếu email nằm trong danh sách quản trị).
5. Giao diện lưu token, đóng hộp, bỏ các cuộc tạm của khách và nạp lịch sử (UC06 bước 1).

**Luồng phụ**

- 1a. **Đăng nhập Google**: khách bấm "Tiếp tục với Google" → Google xác thực và trả mã định danh → hệ thống kiểm tra mã với Google (email đã xác minh) → tìm **Người dùng** theo mã Google hoặc email; chưa có thì tạo mới; tài khoản email sẵn có thì liên kết thêm Google → tiếp bước 4.
- 1b. Trong app Android → không có nút Google (Google chặn đăng nhập trong WebView), chỉ dùng email.
- 2a. Email chưa có tài khoản → UC03.
- 2b. Tài khoản chỉ đăng nhập bằng Google → báo "Tài khoản này đăng nhập bằng Google".
- 3a. Sai email hoặc mật khẩu → báo lỗi, quay lại bước 3.
- 4a. Tài khoản bị khoá → báo "Tài khoản đã bị khoá".

## UC05 – Đăng xuất

| Mục | Nội dung |
|---|---|
| Tác nhân | Người dùng |
| Luồng chính | 1. Người dùng bấm nút đăng xuất. 2. Giao diện xoá token đã lưu, trở về chế độ khách với danh sách cuộc trống. |
| Ghi chú | Không gọi máy chủ (token tự hết hạn sau 7 ngày). Cũng xảy ra tự động khi máy chủ báo phiên hết hạn / tài khoản bị khoá. |

## UC06 – Xem lịch sử hỏi đáp

| Mục | Nội dung |
|---|---|
| Tác nhân | Người dùng |
| Tiền điều kiện | Đã đăng nhập. |
| Luồng chính | 1. Sau khi đăng nhập (hoặc mở lại trang), hệ thống trả tối đa 100 **Hội thoại** của người dùng, mới nhất trước; *Thanh bên* hiển thị tiêu đề. 2. Người dùng chọn một cuộc. 3. Hệ thống kiểm tra cuộc thuộc người dùng và trả toàn bộ **Lượt hỏi đáp** theo thứ tự. 4. *Màn hình hỏi đáp* hiển thị lại các câu hỏi và câu trả lời (kèm nguồn, cảnh báo như lúc hỏi). 5. Người dùng có thể hỏi tiếp trong cuộc này (UC01, luồng phụ 1c). |
| Luồng phụ | 1a. Không tải được danh sách → hiện thông báo lỗi trên thanh bên. 2a. Cuộc đã nạp trước đó → hiển thị ngay, không gọi lại máy chủ. 3a. Cuộc không thuộc người dùng / không tồn tại → "Không tìm thấy cuộc hỏi đáp". |

## UC07 – Xoá cuộc hỏi đáp

| Mục | Nội dung |
|---|---|
| Tác nhân | Người dùng |
| Luồng chính | 1. Người dùng bấm xoá ở một cuộc trên *Thanh bên*. 2. Giao diện hỏi xác nhận. 3. Hệ thống kiểm tra quyền sở hữu, xoá **Hội thoại** cùng mọi **Lượt hỏi đáp** của nó. 4. Cuộc biến mất khỏi danh sách. |
| Luồng phụ | 2a. Không xác nhận → dừng. 3a. Khách → chỉ xoá bản tạm trên trình duyệt. |
| Ghi chú | **Nhật ký hỏi đáp** vẫn giữ để thống kê (chỉ quản trị viên xoá được – UC10). |

## UC08 – Xem thống kê tổng quan

| Mục | Nội dung |
|---|---|
| Tác nhân | Quản trị viên |
| Luồng chính | 1. Quản trị viên mở *Trang quản trị → Tổng quan*, chọn số ngày (mặc định 7). 2. Hệ thống tổng hợp từ **Nhật ký hỏi đáp**: số câu hỏi, số câu của khách, số người dùng, phân bố quyết định Guardrails, Faithfulness trung bình, độ trễ trung bình và p95, 6 tài liệu được trích nhiều nhất, số câu theo ngày. 3. Màn hình hiển thị các số liệu trên. |
| Luồng phụ | 1a. Không phải quản trị viên → 403 "Chỉ quản trị viên được truy cập". |

## UC09 – Tra cứu nhật ký hỏi đáp

| Mục | Nội dung |
|---|---|
| Tác nhân | Quản trị viên |
| Luồng chính | 1. Quản trị viên mở *Hội thoại*, lọc theo quyết định (trả lời / từ chối / cấp cứu…), người hỏi (tất cả / người dùng / khách) và tìm theo nội dung. 2. Hệ thống trả danh sách **Nhật ký hỏi đáp** phân trang (mới nhất trước). 3. Quản trị viên mở một dòng → hệ thống trả chi tiết: câu hỏi, cấu hình, LLM, các lần sinh lại, từng ý và kết quả kiểm tra chéo, đoạn được trích, thời gian từng bước. |
| Luồng phụ | 3a. Nhật ký không còn → "Không tìm thấy". 3b. Chọn dòng để xoá → UC10. |

## UC10 – Xoá nhật ký hỏi đáp (mở rộng UC09)

| Mục | Nội dung |
|---|---|
| Tác nhân | Quản trị viên |
| Luồng chính | 1. Quản trị viên chọn từng dòng hoặc cả trang (tối đa 200), bấm "Xoá N câu đã chọn", xác nhận. 2. Hệ thống xoá các **Nhật ký hỏi đáp**, các **Lượt hỏi đáp** tương ứng trong lịch sử người dùng và **Hội thoại** không còn câu nào. 3. Màn hình báo số nhật ký / câu / cuộc đã xoá và tải lại danh sách. |
| Ghi chú | Không hoàn tác được. |

## UC11 – Cấu hình hệ thống

| Mục | Nội dung |
|---|---|
| Tác nhân | Quản trị viên |
| Tiền điều kiện | Đăng nhập bằng email nằm trong danh sách quản trị (`ADMIN_EMAILS` trong tệp cấu hình máy chủ – không phân quyền trên giao diện). |
| Hậu điều kiện | **Cấu hình hệ thống** mới có hiệu lực ngay cho mọi câu hỏi sau, giữ nguyên sau khi khởi động lại máy chủ. |
| Luồng chính | 1. Quản trị viên mở *Cấu hình*. 2. Hệ thống trả giá trị hiện hành, giá trị mặc định, thời điểm và người sửa gần nhất. 3. Quản trị viên sửa: cấu hình trả lời, LLM và mô hình, bên kiểm tra chéo, top-k, dịch câu hỏi, chuyển dự phòng, ngưỡng Faithfulness, số lần sinh lại, ngưỡng bằng chứng, ngưỡng Prompt Guard. 4. Quản trị viên bấm "Lưu". 5. Hệ thống kiểm tra giá trị hợp lệ, lưu **Cấu hình hệ thống** kèm email người sửa và áp dụng ngay. 6. Màn hình hiện giá trị mới. |
| Luồng phụ | 3a. Bấm "Khôi phục mặc định" + xác nhận → hệ thống lưu lại giá trị mặc định trong tệp cấu hình, tiếp bước 6. 5a. Giá trị ngoài phạm vi (ví dụ ngưỡng > 1) → báo lỗi 422, không lưu. |

## UC12 – So sánh cấu hình

| Mục | Nội dung |
|---|---|
| Tác nhân chính / phụ | Quản trị viên / Dịch vụ LLM |
| Luồng chính | 1. Trong *Cấu hình → So sánh*, quản trị viên nhập câu hỏi, chọn 2 cấu hình (ví dụ `llm_only` và `hybrid_rag_guard`) và LLM. 2. Hệ thống chạy lần lượt từng cấu hình như UC01 bước 2–9 (không lưu vào lịch sử, có ghi nhật ký). 3. Màn hình hiển thị hai kết quả cạnh nhau, xem được nguồn (UC02). |
| Luồng phụ | 2a. Hết hạn mức / lỗi LLM → báo lỗi. |
| Ghi chú | Phục vụ trình diễn khác biệt giữa các cấu hình. |

## UC13 – Khoá / mở khoá người dùng

| Mục | Nội dung |
|---|---|
| Tác nhân | Quản trị viên |
| Luồng chính | 1. Quản trị viên mở *Người dùng*; hệ thống trả danh sách **Người dùng** (vai trò, cách đăng nhập, ngày tạo, lần truy cập cuối, số cuộc hỏi đáp). 2. Quản trị viên bấm khoá (hoặc mở khoá) một tài khoản. 3. Hệ thống cập nhật trạng thái. Tài khoản bị khoá bị đăng xuất ở lần gọi kế tiếp và không đăng nhập lại được. |
| Luồng phụ | 3a. Tài khoản quản trị → "Không khoá tài khoản quản trị". |

## UC14 – Xem danh sách bệnh hỗ trợ

| Mục | Nội dung |
|---|---|
| Tác nhân | Khách |
| Luồng chính | 1. Khi mở *Màn hình hỏi đáp*, hệ thống trả danh sách **Chủ đề bệnh** đang hỗ trợ (102 bệnh, đọc từ danh mục chủ đề). 2. Người dùng bấm "Xem danh sách" để xem. |
| Ghi chú | Thêm bệnh = thêm một dòng danh mục + tài liệu, không sửa giao diện. |

## UC15 – Nhập câu hỏi bằng giọng nói (mở rộng UC01)

| Mục | Nội dung |
|---|---|
| Tác nhân | Khách |
| Luồng chính | 1. Người dùng bấm nút micro trong ô nhập. 2. Trình duyệt (Web Speech API) hoặc app Android (plugin nhận dạng giọng nói) xin quyền micro và nhận dạng tiếng Việt. 3. Chữ nhận dạng được điền dần vào ô nhập. 4. Ngừng nói thì nhận dạng tự dừng (hoặc bấm lại micro); người dùng sửa nếu cần rồi gửi (UC01 bước 1). |
| Luồng phụ | 1a. Trình duyệt không hỗ trợ (ví dụ Firefox) → không hiện nút micro. 2a. Từ chối quyền micro → báo lỗi (app Android hướng dẫn vào Cài đặt cấp quyền Micro). |
| Ghi chú | Chỉ điền chữ, không tự gửi. Âm thanh không gửi về máy chủ của hệ thống – việc nhận dạng do trình duyệt / Android đảm nhận (có thể dùng dịch vụ nhận dạng của Google). Chức năng ngoài đề cương. |

---

## Hạn chế ghi nhận khi đặc tả (đưa vào báo cáo)

- Chưa có chức năng quên mật khẩu / đổi mật khẩu.
- Vai trò quản trị gán qua tệp cấu hình máy chủ, chưa có phân quyền trên giao diện.
- Nạp / duyệt tài liệu thực hiện bằng script dòng lệnh, chưa có giao diện quản lý tài liệu.
- Không có vai trò bác sĩ riêng; mọi người dùng dùng chung chức năng tra cứu.
