"""Quét tham số ghép RRF trên tập dev (chọn tham số), rồi xác nhận cấu hình đã chọn trên tập test.

Mỗi câu có `expected_chunk_ids` được tìm sẵn 3 danh sách xếp hạng (50 đoạn mỗi danh sách):
BM25 với câu gốc, BM25 với bản dịch tiếng Anh, tìm kiếm vector. Sau đó ghép RRF ngoại tuyến với từng bộ tham số:
- số ứng viên lấy từ mỗi danh sách: 20 / 30 / 50
- hằng số k của RRF: 60 / 30 / 10
- trọng số danh sách vector: 1 / 1,5 / 2 / 3 (mỗi danh sách BM25 trọng số 1)

Bản dịch tiếng Anh lấy lại từ lần đo truy xuất đã lưu (không gọi LLM) để kết quả lặp lại được:
dev  – eval/results/retrieval_20261113_0009.csv, test – eval/results/retrieval_20261206_1213.csv.

Chỉ số (5 đoạn đầu là số đoạn đưa vào LLM):
- Trúng@5 : số câu có ít nhất một đoạn đúng trong 5 kết quả đầu
- R@5     : trung bình Recall@5 (tỉ lệ đoạn đúng của mỗi câu nằm trong 5 kết quả đầu)
- MRR@10  : trung bình 1 / hạng của đoạn đúng đầu tiên trong 10 kết quả đầu

Cách chạy (Docker đang chạy Elasticsearch + Milvus):
    .venv/Scripts/python eval/sweep_rrf.py
Kết quả: eval/results/sweep_rrf_dev.csv (toàn bộ lưới trên dev) và in bảng tóm tắt.
"""

import csv
import itertools
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "backend"))

from app.search import SearchFilters, bm25_search, rrf_fuse, vector_search  # noqa: E402

QUESTIONS = ROOT / "eval" / "questions.jsonl"
RESULTS = ROOT / "eval" / "results"
TRANSLATIONS = {"dev": RESULTS / "retrieval_20261113_0009.csv", "test": RESULTS / "retrieval_20261206_1213.csv"}
DEPTH = 50
CANDIDATES = (20, 30, 50)
RRF_K = (60, 30, 10)
VECTOR_WEIGHT = (1.0, 1.5, 2.0, 3.0)
BASELINE = (20, 60, 1.0)   # cấu hình trước khi tinh chỉnh
CHOSEN = (20, 10, 2.0)     # cấu hình đang dùng (backend/app/config.py)


def load_translations(path: Path) -> dict[str, str]:
    with path.open(encoding="utf-8") as f:
        return {r["id"]: r["translated_query"] for r in csv.DictReader(f)
                if r["mode"] == "hybrid_translate" and r.get("translated_query")}


def rankings(question: str, english: str | None) -> dict[str, list[str]]:
    filters = SearchFilters()
    lists = {"bm25": [cid for cid, _ in bm25_search(question, DEPTH, filters)],
             "vector": [cid for cid, _ in vector_search(question, DEPTH, filters)]}
    if english:
        lists["bm25_2"] = [cid for cid, _ in bm25_search(english, DEPTH, filters)]
    return lists


def score(cached: list[tuple[dict, set[str]]], candidates: int, k: int, w: float) -> dict:
    hit5 = r5 = mrr = 0.0
    for lists, relevant in cached:
        fused = rrf_fuse({m: ids[:candidates] for m, ids in lists.items()}, k, {"vector": w})
        ranked = [cid for cid, _ in fused]
        top5 = set(ranked[:5])
        hit5 += bool(top5 & relevant)
        r5 += len(top5 & relevant) / len(relevant)
        mrr += next((1 / i for i, cid in enumerate(ranked[:10], 1) if cid in relevant), 0.0)
    n = len(cached)
    return {"hit5": int(hit5), "n": n, "R@5": round(r5 / n, 3), "MRR@10": round(mrr / n, 3)}


def prepare(split: str) -> list[tuple[dict, set[str]]]:
    english = load_translations(TRANSLATIONS[split])
    questions = [json.loads(line) for line in QUESTIONS.open(encoding="utf-8") if line.strip()]
    labelled = [q for q in questions if q.get("split") == split and q.get("expected_chunk_ids")]
    return [(rankings(q["question"], english.get(q["id"])), set(q["expected_chunk_ids"])) for q in labelled]


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    dev = prepare("dev")
    rows = []
    for c, k, w in itertools.product(CANDIDATES, RRF_K, VECTOR_WEIGHT):
        rows.append({"candidates": c, "rrf_k": k, "vector_weight": w, **score(dev, c, k, w)})
    out = RESULTS / "sweep_rrf_dev.csv"
    with out.open("w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    print(f"Tập dev: {len(dev)} câu có nhãn đoạn đúng; {len(rows)} bộ tham số → {out.name}")
    print("ứng viên  k   w_vector  Trúng@5   R@5    MRR@10")
    for r in sorted(rows, key=lambda r: (-r["hit5"], -r["MRR@10"])):
        print(f"{r['candidates']:>6} {r['rrf_k']:>4} {r['vector_weight']:>6}   {r['hit5']:>3}/{r['n']}  {r['R@5']:.3f}  {r['MRR@10']:.3f}")

    test = prepare("test")
    for name, (c, k, w) in (("trước tinh chỉnh", BASELINE), ("đang dùng", CHOSEN)):
        d, t = score(dev, c, k, w), score(test, c, k, w)
        print(f"{name} (ứng viên {c}, k={k}, w={w}): dev {d['hit5']}/{d['n']} R@5 {d['R@5']} MRR {d['MRR@10']} | "
              f"test {t['hit5']}/{t['n']} R@5 {t['R@5']} MRR {t['MRR@10']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
