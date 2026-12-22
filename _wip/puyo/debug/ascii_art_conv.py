# /// script
# dependencies = [
#     "rich",
# ]
# ///

import argparse
import sys
from rich.console import Console

console = Console()

def convert_to_fullwidth(text: str) -> str:
    """半角のスペース、英数字、記号を対応する全角文字に常時変換する"""
    translated = []
    for c in text:
        code = ord(c)
        if code == 0x20:
            translated.append(chr(0x3000))  # 全角スペース
        elif 0x21 <= code <= 0x7E:
            translated.append(chr(code + 0xFEE0))  # 全角英数・記号
        else:
            translated.append(c)
    return "".join(translated)

def measure_ascii(text: str):
    lines = text.splitlines()
    height = len(lines)
    width = max(len(line) for line in lines) if lines else 0
    return {
        "width": width,
        "height": height,
        "lines": lines
    }

def main():
    parser = argparse.ArgumentParser(description="ASCII Art Fullwidth Converter & Size Measurer for uv")
    parser.add_argument("file", nargs="?", type=argparse.FileType("r"), default=None, help="Path to ASCII art file")
    args = parser.parse_args()

    if args.file is None:
        if sys.stdin.isatty():
            console.print("[yellow]アスキーアートを貼り付けてください（入力完了後、Ctrl+D [macOS/Linux] または Ctrl+Z [Windows] を押すと実行されます）：[/yellow]")
        content = sys.stdin.read()
    else:
        content = args.file.read()

    if not content.strip():
        console.print("[red]Error: 入力されたデータが空です。[/red]")
        sys.exit(1)

    # 常に全角変換を適用
    converted_content = convert_to_fullwidth(content)
    result = measure_ascii(converted_content)

    # 左右の縦棒を一切使わず、プレーンな境界線で挟むことでコピペ性と視認性を両立
    sys.stdout.write("\n=== 変換結果 ===\n")
    sys.stdout.write(converted_content)
    if not converted_content.endswith("\n"):
        sys.stdout.write("\n")
    sys.stdout.write("===============\n\n")
    
    console.print(f"[bold cyan]測定結果[/bold cyan] — 幅: {result['width']} 文字 / 高さ: {result['height']} 行")

if __name__ == "__main__":
    main()
