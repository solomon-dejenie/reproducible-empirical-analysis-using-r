#!/usr/bin/env python3
"""Build ONE PDF containing the R code (Part A) and its run output (Part B).

Usage:
  python build_submission_pdf.py --code yale_predoc_submission.R \
      --outputs outputs --out Yale_R_Code_Sample.pdf
  (optional) --watermark "TEXT"   draws TEXT diagonally on the output pages

Requires: pip install reportlab pillow
The output section is read from the folder written by the R script
(outputs/logs/RUN_SUMMARY.txt, outputs/tables/*.csv, outputs/figures/*.png);
nothing is computed or invented here.
"""
import argparse, csv, io, os, textwrap
from PIL import Image
from reportlab.lib import colors
from reportlab.lib.pagesizes import letter
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import inch
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (BaseDocTemplate, Frame, Image as RLImage, KeepTogether,
                                PageBreak, PageTemplate, Paragraph, Preformatted, Spacer,
                                Table, TableStyle)

YALE = colors.HexColor("#00356B")
GOLD = colors.HexColor("#A67C00")

ap = argparse.ArgumentParser()
ap.add_argument("--code", required=True)
ap.add_argument("--outputs", required=True)
ap.add_argument("--out", required=True)
ap.add_argument("--watermark", default="")
ap.add_argument("--author", default="Solomon Dejenie")
args = ap.parse_args()

# ----------------------------------------------------------------- fonts ----
MONO, MONO_BOLD = "Courier", "Courier-Bold"
for path in ["/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
             "C:/Windows/Fonts/consola.ttf", "/Library/Fonts/Menlo.ttc"]:
    if os.path.exists(path) and path.endswith(".ttf"):
        pdfmetrics.registerFont(TTFont("CodeMono", path))
        MONO = "CodeMono"
        break

ss = getSampleStyleSheet()
H1 = ParagraphStyle("H1", parent=ss["Heading1"], textColor=YALE, fontSize=15, spaceAfter=6)
H2 = ParagraphStyle("H2", parent=ss["Heading2"], textColor=YALE, fontSize=11.5, spaceBefore=10, spaceAfter=4)
BODY = ParagraphStyle("B", parent=ss["BodyText"], fontSize=9, leading=12)
CAP = ParagraphStyle("C", parent=ss["BodyText"], fontSize=7.5, leading=9.5, textColor=colors.HexColor("#555555"))
CELL = ParagraphStyle("Cell", parent=ss["BodyText"], fontSize=6.6, leading=8)
CELLH = ParagraphStyle("CellH", parent=CELL, textColor=colors.white, fontName="Helvetica-Bold")
CODE = ParagraphStyle("Code", fontName=MONO, fontSize=6.4, leading=7.7)
OUTTXT = ParagraphStyle("Out", fontName=MONO, fontSize=7, leading=8.6)

W, H = letter
LM = RM = 0.6 * inch
TM, BM = 0.75 * inch, 0.65 * inch
FRAME_W = W - LM - RM

code_name = os.path.basename(args.code)
state = {"part": ""}

def decorate(c, doc):
    c.saveState()
    c.setFont("Helvetica", 7.5)
    c.setFillColor(colors.HexColor("#666666"))
    if doc.page > 1:
        c.drawString(LM, H - 0.45 * inch, f"{args.author}  |  R coding sample  |  {state['part']}")
        c.drawRightString(W - RM, 0.4 * inch, f"Page {doc.page}")
        c.setStrokeColor(GOLD); c.setLineWidth(0.6)
        c.line(LM, H - 0.5 * inch, W - RM, H - 0.5 * inch)
    if args.watermark and state["part"].startswith("Part B"):
        c.setFont("Helvetica-Bold", 30); c.setFillColor(colors.Color(0.85, 0.1, 0.1, alpha=0.12))
        c.translate(W / 2, H / 2); c.rotate(35)
        c.drawCentredString(0, 0, args.watermark)
    c.restoreState()

doc = BaseDocTemplate(args.out, pagesize=letter, leftMargin=LM, rightMargin=RM,
                      topMargin=TM, bottomMargin=BM,
                      title="R Coding Sample: Public Debt, Interest Burdens, and Private-Sector Credit in SSA",
                      author=args.author)
doc.addPageTemplates([PageTemplate(id="p", frames=[Frame(LM, BM, FRAME_W, H - TM - BM, id="f")],
                                   onPageEnd=decorate)])

def mark(part):
    """Flowable that switches the running header text."""
    from reportlab.platypus.flowables import Flowable
    class _M(Flowable):
        def wrap(self, aw, ah): return (0, 0)
        def draw(self): state["part"] = part
    return _M()

# --------------------------------------------------------------- helpers ----
def read_csv(path):
    with open(path, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))

def fmt(v, sig=4):
    if v is None or v == "" or v == "NA": return ""
    try:
        x = float(v)
        if x != x: return ""
        if float(v).is_integer() and abs(x) < 1e12 and "." not in v and "e" not in v.lower(): return str(int(x))
        return f"{x:.{sig}g}"
    except ValueError:
        return v

def esc(s):
    return str(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")

def table(rows, cols, widths=None, headers=None, max_rows=None):
    if not rows: return Paragraph("(table not found in outputs)", CAP)
    if max_rows: rows = rows[:max_rows]
    cols = [c for c in cols if c in rows[0]]
    hdr = [Paragraph(esc((headers or {}).get(c, c)), CELLH) for c in cols]
    data = [hdr] + [[Paragraph(esc(fmt(r.get(c, ""))), CELL) for c in cols] for r in rows]
    if widths is None:
        widths = [FRAME_W / len(cols)] * len(cols)
    else:
        tot = sum(widths); widths = [FRAME_W * w / tot for w in widths]
    t = Table(data, colWidths=widths, repeatRows=1)
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), YALE),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#F2F5F9")]),
        ("GRID", (0, 0), (-1, -1), 0.25, colors.HexColor("#C5CEDB")),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("TOPPADDING", (0, 0), (-1, -1), 2), ("BOTTOMPADDING", (0, 0), (-1, -1), 2),
        ("LEFTPADDING", (0, 0), (-1, -1), 3), ("RIGHTPADDING", (0, 0), (-1, -1), 3),
    ]))
    return t

def figure(path, title, caption, max_h=7.6 * inch):
    if not os.path.exists(path): return []
    im = Image.open(path).convert("RGB")
    scale = min(1.0, 1700 / im.width)
    if scale < 1: im = im.resize((int(im.width * scale), int(im.height * scale)), Image.LANCZOS)
    buf = io.BytesIO(); im.save(buf, "JPEG", quality=88); buf.seek(0)
    w, h = FRAME_W, FRAME_W * im.height / im.width
    if h > max_h: w, h = w * max_h / h, max_h
    return [KeepTogether([Paragraph(f"<b>{esc(title)}</b>", BODY), RLImage(buf, width=w, height=h),
                          Paragraph(esc(caption), CAP), Spacer(1, 8)])]

# ------------------------------------------------------------------ cover ----
out_dir = args.outputs
summary_path = os.path.join(out_dir, "logs", "RUN_SUMMARY.txt")
summary_txt = open(summary_path, encoding="utf-8").read() if os.path.exists(summary_path) else "(RUN_SUMMARY.txt not found)"
run_time = next((l.split(":", 1)[1].strip() for l in summary_txt.splitlines() if l.startswith("Run time")), "n/a")

story = [mark("Cover"), Spacer(1, 1.3 * inch),
         Paragraph("Public Debt, Interest Burdens, and Private-Sector Credit in Sub-Saharan Africa", H1),
         Paragraph("A reproducible two-way fixed-effects analysis with small-cluster inference", BODY),
         Spacer(1, 10),
         Paragraph("<b>R coding sample</b> &mdash; Yale Pre-Doctoral Fellowship application", BODY),
         Paragraph(f"<b>Author:</b> {esc(args.author)}", BODY),
         Paragraph(f"<b>Output generated by the script on:</b> {esc(run_time)}", BODY),
         Spacer(1, 18),
         Paragraph("Contents", H2),
         Paragraph(f"<b>Part A.</b> Complete R source code ({esc(code_name)}), with line numbers.", BODY),
         Paragraph("<b>Part B.</b> Output of that code: run summary, sample attrition, estimates, "
                   "small-cluster inference, verification, and figures.", BODY),
         Spacer(1, 14),
         Paragraph("The estimates are conditional associations from a two-way fixed-effects model, not causal "
                   "effects. Because the regression sample has few country clusters, restricted wild cluster "
                   "bootstrap-t p-values are the primary inference; conventional cluster-robust p-values are secondary.",
                   BODY)]
if args.watermark:
    story += [Spacer(1, 14), Paragraph(f"<font color='#B00020'><b>{esc(args.watermark)}</b></font>", BODY)]
story += [PageBreak()]

# ----------------------------------------------------------------- Part A ----
story += [mark("Part A: R source code"), Paragraph("Part A. R source code", H1)]
src = open(args.code, encoding="utf-8").read().replace("\r\n", "\n").split("\n")
if src and src[-1] == "": src.pop()
width_chars = 132
lines = []
for n, line in enumerate(src, 1):
    line = line.replace("\t", "    ")
    chunks = textwrap.wrap(line, width_chars - 6, drop_whitespace=False, replace_whitespace=False,
                           subsequent_indent="      ") or [""]
    for k, ch in enumerate(chunks):
        lines.append((f"{n:>4}  " if k == 0 else "      ") + ch)
PER = 90
for i in range(0, len(lines), PER):
    story.append(Preformatted("\n".join(lines[i:i + PER]), CODE))
story.append(PageBreak())

# ----------------------------------------------------------------- Part B ----
tdir, fdir = os.path.join(out_dir, "tables"), os.path.join(out_dir, "figures")
T = lambda name: read_csv(os.path.join(tdir, name)) if os.path.exists(os.path.join(tdir, name)) else []

story += [mark("Part B: output"), Paragraph("Part B. Output of the code", H1),
          Paragraph("Run summary (outputs/logs/RUN_SUMMARY.txt)", H2)]
body = summary_txt.split("Files written by this run:")[0].rstrip()
story += [Preformatted(body, OUTTXT)]

story += [Paragraph("B1. Sample transparency", H2),
          Paragraph("Initial panel, complete-case sample, and final regression sample (after fixed-effect "
                    "singletons are removed).", CAP),
          table(T("sample_summary.csv"), ["sample", "countries", "country_year_obs", "years_spanned", "pct_of_initial_obs"],
                widths=[3, 1, 1.3, 1.2, 1.3],
                headers={"country_year_obs": "obs", "pct_of_initial_obs": "% of initial"}),
          Spacer(1, 6),
          table(T("sample_flow.csv"), ["step", "requirement", "n_obs", "n_countries", "obs_dropped_at_step", "pct_of_initial_obs"],
                widths=[0.6, 4.2, 1, 1.1, 1.4, 1.3],
                headers={"obs_dropped_at_step": "dropped", "pct_of_initial_obs": "% of initial"})]

story += [Paragraph("B2. Main estimates (two-way fixed effects, country-clustered)", H2),
          table(T("twfe_focal_coefs.csv"),
                ["variable_label", "coef", "std_err", "t_stat", "p_value", "p_value_t_Gminus1", "ci_low", "ci_high"],
                widths=[3, 1, 1, 1, 1, 1.3, 1, 1],
                headers={"variable_label": "variable", "p_value_t_Gminus1": "p t(G-1)", "ci_low": "CI low (t)", "ci_high": "CI high (t)"})]

story += [Paragraph("B3. Inference with few clusters", H2),
          Paragraph("Same coefficients under four inference methods. Wild cluster bootstrap-t is the primary "
                    "inference; the normal approximation is shown for comparison only.", CAP),
          table(T("inference_comparison.csv"),
                ["variable_label", "method", "estimate", "std_err", "statistic", "p_value", "status"],
                widths=[2.2, 4.2, 1, 1, 1, 1, 1.1], headers={"variable_label": "variable"}),
          Spacer(1, 6)]
scs = T("small_cluster_summary.csv")
if scs:
    kv = [{"quantity": k, "value": v} for k, v in scs[0].items()]
    story += [Paragraph("Cluster diagnostics", BODY), table(kv, ["quantity", "value"], widths=[3, 2])]

story += [Paragraph("B4. Independent verification (fixest vs explicit-dummy OLS)", H2),
          table(T("twfe_independent_verification.csv"),
                ["term", "twfe_coef", "dummy_ols_coef", "absolute_difference", "within_tolerance"],
                widths=[3, 1.3, 1.3, 1.5, 1.2])]

story += [Paragraph("B5. Descriptive statistics", H2),
          table(T("descriptive_statistics.csv"), ["sample", "label", "n", "mean", "sd", "median", "min", "max"],
                widths=[3, 3.4, 0.7, 1, 1, 1, 1, 1])]

story += [PageBreak(), Paragraph("B6. Figures", H2)]
FIGS = [
    ("coverage.png", "Indicator coverage", "Share of non-missing country-years per indicator in the initial panel."),
    ("sample_flow.png", "Sample attrition", "Observations and countries retained as each requirement is added."),
    ("sample_inclusion_map.png", "Which country-years enter the regression?",
     "Blue: estimation sample; gold: complete case dropped as fixed-effect singleton; light: missing a required variable."),
    ("outcome_trend.png", "Outcome trend", "Cross-country mean and median of private credit (% GDP). Descriptive only."),
    ("twfe_focal_coefficients.png", "TWFE focal coefficients", "Estimates with 95% t(G-1) intervals, clustered by country."),
    ("inference_pvalues.png", "p-values by inference method", "Analytical versus wild cluster bootstrap-t p-values."),
    ("leave_one_country_out.png", "Leave-one-country-out", "Coefficients when each country is removed in turn."),
    ("cluster_sizes.png", "Cluster sizes", "Estimation observations contributed by each country."),
    ("variable_distributions.png", "Variable distributions", "Histograms of model variables in the regression sample."),
    ("added_variable_plots.png", "Added-variable plots", "Partial regressions; slope equals the TWFE coefficient."),
]
for fn, title, cap in FIGS:
    story += figure(os.path.join(fdir, fn), title, cap)

doc.build(story)
print("wrote", args.out)
