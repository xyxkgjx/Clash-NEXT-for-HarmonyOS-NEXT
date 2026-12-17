import { LIGHT_PALETTE, ThemePalette } from '../model/Types';
import { openExternalUrl } from '../utils/FileHelper';

type MdInlineKind = 'plain' | 'bold' | 'italic' | 'code' | 'boldCode' | 'link';

interface MdInlineRun {
  kind: MdInlineKind;
  text: string;
  url: string;
}

type MdBlockKind = 'h1' | 'h2' | 'h3' | 'paragraph' | 'bullet' | 'ordered' | 'quote' | 'code' | 'hr';

interface MdBlock {
  kind: MdBlockKind;
  indent: number;
  prefix: string;
  codeLang: string;
  codeText: string;
  runs: MdInlineRun[];
}

function pushBoldSegmentRuns(segment: string, out: MdInlineRun[]): void {
  let pos = 0;
  while (pos < segment.length) {
    const tick = segment.indexOf('`', pos);
    if (tick < 0) {
      out.push({ kind: 'bold', text: segment.substring(pos), url: '' });
      return;
    }
    const closeTick = segment.indexOf('`', tick + 1);
    if (closeTick < 0) {
      out.push({ kind: 'bold', text: segment.substring(pos), url: '' });
      return;
    }
    if (tick > pos) {
      out.push({ kind: 'bold', text: segment.substring(pos, tick), url: '' });
    }
    const inner = segment.substring(tick + 1, closeTick);
    if (inner.length > 0) {
      out.push({ kind: 'boldCode', text: inner, url: '' });
    }
    pos = closeTick + 1;
  }
}

function parseInlineRuns(input: string): MdInlineRun[] {
  const runs: MdInlineRun[] = [];
  if (input.length === 0) {
    return runs;
  }

  let plainBuf = '';
  const flushPlain = (): void => {
    if (plainBuf.length > 0) {
      runs.push({ kind: 'plain', text: plainBuf, url: '' });
      plainBuf = '';
    }
  };

  let i = 0;
  while (i < input.length) {
    const ch = input.charAt(i);

    // Markdown link: [label](url)
    if (ch === '[') {
      const closeBracket = input.indexOf(']', i + 1);
      if (closeBracket > i + 1 && closeBracket + 1 < input.length && input.charAt(closeBracket + 1) === '(') {
        const closeParen = input.indexOf(')', closeBracket + 2);
        if (closeParen > closeBracket + 2) {
          const label = input.substring(i + 1, closeBracket);
          const url = input.substring(closeBracket + 2, closeParen).trim();
          if (url.length > 0) {
            flushPlain();
            runs.push({ kind: 'link', text: label, url: url });
            i = closeParen + 1;
            continue;
          }
        }
      }
    }

    // Bold: **...**
    if (ch === '*' && i + 1 < input.length && input.charAt(i + 1) === '*') {
      const closeBold = input.indexOf('**', i + 2);
      if (closeBold > i + 2) {
        flushPlain();
        const innerBold = input.substring(i + 2, closeBold);
        pushBoldSegmentRuns(innerBold, runs);
        i = closeBold + 2;
        continue;
      }
    }

    // Inline code: `...`
    if (ch === '`') {
      const closeCode = input.indexOf('`', i + 1);
      if (closeCode > i + 1) {
        flushPlain();
        runs.push({ kind: 'code', text: input.substring(i + 1, closeCode), url: '' });
        i = closeCode + 1;
        continue;
      }
    }

    // Italic: *...*
    if (ch === '*' && (i + 1 >= input.length || input.charAt(i + 1) !== '*')) {
      const closeItalic = input.indexOf('*', i + 1);
      if (closeItalic > i + 1) {
        flushPlain();
        runs.push({ kind: 'italic', text: input.substring(i + 1, closeItalic), url: '' });
        i = closeItalic + 1;
        continue;
      }
    }

    plainBuf += ch;
    i++;
  }

  flushPlain();
  return runs;
}

function parseMarkdownBlocks(md: string): MdBlock[] {
  const blocks: MdBlock[] = [];
  if (md.length === 0) {
    return blocks;
  }

  const lines = md.replace(/\r\n/g, '\n').split('\n');
  let i = 0;

  while (i < lines.length) {
    const raw = lines[i];
    const trimmed = raw.trim();

    if (trimmed.length === 0) {
      i++;
      continue;
    }

    // Fenced code block ```
    if (trimmed.startsWith('```')) {
      const lang = trimmed.substring(3).trim();
      const codeLines: string[] = [];
      i++;
      while (i < lines.length) {
        if (lines[i].trim().startsWith('```')) {
          i++;
          break;
        }
        codeLines.push(lines[i]);
        i++;
      }
      blocks.push({
        kind: 'code',
        indent: 0,
        prefix: '',
        codeLang: lang,
        codeText: codeLines.join('\n'),
        runs: []
      });
      continue;
    }

    // Horizontal rule --- / *** / ___
    if (/^(\-{3,}|\*{3,}|_{3,})$/.test(trimmed)) {
      blocks.push({
        kind: 'hr',
        indent: 0,
        prefix: '',
        codeLang: '',
        codeText: '',
        runs: []
      });
      i++;
      continue;
    }

    // Headings # / ## / ### / ####
    const headingMatch = trimmed.match(/^(#{1,4})\s+(.*)$/);
    if (headingMatch && headingMatch.length >= 3) {
      const hashes = headingMatch[1].length;
      const kind: MdBlockKind = hashes === 1 ? 'h1' : (hashes === 2 ? 'h2' : 'h3');
      blocks.push({
        kind: kind,
        indent: 0,
        prefix: '',
        codeLang: '',
        codeText: '',
        runs: parseInlineRuns(headingMatch[2].trim())
      });
      i++;
      continue;
    }

    // Unordered list items
    const bulletMatch = raw.match(/^(\s*)[-*+•]\s+(.*)$/);
    if (bulletMatch && bulletMatch.length >= 3) {
      const leadSpaces = bulletMatch[1].length;
      const indent = leadSpaces >= 2 ? 1 : 0;
      blocks.push({
        kind: 'bullet',
        indent: indent,
        prefix: indent > 0 ? '◦' : '•',
        codeLang: '',
        codeText: '',
        runs: parseInlineRuns(bulletMatch[2].trim())
      });
      i++;
      continue;
    }

    // Ordered list items
    const orderedMatch = raw.match(/^(\s*)(\d+\.)\s+(.*)$/);
    if (orderedMatch && orderedMatch.length >= 4) {
      const leadSpaces = orderedMatch[1].length;
      blocks.push({
        kind: 'ordered',
        indent: leadSpaces >= 2 ? 1 : 0,
        prefix: orderedMatch[2],
        codeLang: '',
        codeText: '',
        runs: parseInlineRuns(orderedMatch[3].trim())
      });
      i++;
      continue;
    }

    // Blockquote >
    const quoteMatch = raw.match(/^\s*>\s?(.*)$/);
    if (quoteMatch && quoteMatch.length >= 2) {
      blocks.push({
        kind: 'quote',
        indent: 0,
        prefix: '',
        codeLang: '',
        codeText: '',
        runs: parseInlineRuns(quoteMatch[1].trim())
      });
      i++;
      continue;
    }

    // Paragraph
    blocks.push({
      kind: 'paragraph',
      indent: 0,
      prefix: '',
      codeLang: '',
      codeText: '',
      runs: parseInlineRuns(trimmed)
    });
    i++;
  }

  return blocks;
}

@Component
export struct MarkdownView {
  @Prop content: string = '';
  @Prop fontScale: number = 1.0;
  @Prop palette: ThemePalette = LIGHT_PALETTE;

  private sz(base: number): number {
    return Math.round(base * this.fontScale);
  }

  @Builder
  buildRichText(runs: MdInlineRun[], baseSize: number, baseColor: string, isHeading: boolean) {
    Text() {
      ForEach(runs, (run: MdInlineRun, rIdx: number) => {
        if (run.kind === 'bold') {
          Span(run.text)
            .fontSize(this.sz(baseSize))
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.textPrimary)
        } else if (run.kind === 'boldCode') {
          Span(` ${run.text} `)
            .fontSize(this.sz(Math.max(11, baseSize - 1)))
            .fontWeight(FontWeight.Bold)
            .fontFamily('monospace')
            .fontColor(this.palette.accent)
            .textBackgroundStyle({ color: this.palette.bgCard, radius: 4 })
        } else if (run.kind === 'code') {
          Span(` ${run.text} `)
            .fontSize(this.sz(Math.max(11, baseSize - 1)))
            .fontWeight(FontWeight.Medium)
            .fontFamily('monospace')
            .fontColor(this.palette.accent)
            .textBackgroundStyle({ color: this.palette.bgCard, radius: 4 })
        } else if (run.kind === 'italic') {
          Span(run.text)
            .fontSize(this.sz(baseSize))
            .fontStyle(FontStyle.Italic)
            .fontColor(baseColor)
        } else if (run.kind === 'link') {
          Span(run.text)
            .fontSize(this.sz(baseSize))
            .fontColor(this.palette.accent)
            .decoration({ type: TextDecorationType.Underline, color: this.palette.accent })
            .onClick(() => {
              if (run.url.length > 0) {
                openExternalUrl(run.url, this.getUIContext());
              }
            })
        } else {
          Span(run.text)
            .fontSize(this.sz(baseSize))
            .fontWeight(isHeading ? FontWeight.Bold : FontWeight.Normal)
            .fontColor(baseColor)
        }
      }, (run: MdInlineRun, rIdx: number) => `${rIdx}_${run.kind}_${run.text}`)
    }
    .lineHeight(this.sz(isHeading ? baseSize + 6 : 20))
    .width('100%')
  }

  build() {
    Column({ space: 6 }) {
      ForEach(parseMarkdownBlocks(this.content), (block: MdBlock, idx: number) => {
        if (block.kind === 'h1' || block.kind === 'h2' || block.kind === 'h3') {
          Column() {
            this.buildRichText(
              block.runs,
              block.kind === 'h1' ? 15.5 : (block.kind === 'h2' ? 14.5 : 13.5),
              this.palette.textPrimary,
              true
            )
          }
          .width('100%')
          .margin({ top: idx > 0 ? 6 : 0, bottom: 2 })
        } else if (block.kind === 'hr') {
          Divider()
            .color(this.palette.divider)
            .strokeWidth(0.8)
            .margin({ top: 4, bottom: 4 })
        } else if (block.kind === 'code') {
          Column({ space: 4 }) {
            if (block.codeLang.length > 0) {
              Text(block.codeLang)
                .fontSize(this.sz(10.5))
                .fontColor(this.palette.textMuted)
            }
            Text(block.codeText)
              .fontSize(this.sz(11.5))
              .lineHeight(this.sz(17))
              .fontFamily('monospace')
              .fontColor(this.palette.textPrimary)
              .copyOption(CopyOptions.LocalDevice)
              .width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding(10)
          .borderRadius(8)
          .backgroundColor(this.palette.bgCard)
          .border({ width: 1, color: this.palette.border })
        } else if (block.kind === 'bullet' || block.kind === 'ordered') {
          Row({ space: 6 }) {
            Text(block.prefix)
              .fontSize(this.sz(12.5))
              .lineHeight(this.sz(20))
              .fontWeight(block.kind === 'ordered' ? 600 : FontWeight.Bold)
              .fontColor(
                block.kind === 'ordered'
                  ? this.palette.textSecondary
                  : (block.indent > 0 ? this.palette.textMuted : this.palette.accent)
              )

            Column() {
              this.buildRichText(block.runs, 12.5, this.palette.textSecondary, false)
            }
            .layoutWeight(1)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
          .padding({ left: block.indent > 0 ? 14 : 0 })
        } else if (block.kind === 'quote') {
          Row() {
            this.buildRichText(block.runs, 12.5, this.palette.textSecondary, false)
          }
          .width('100%')
          .padding({ left: 10, top: 2, bottom: 2 })
          .border({ width: { left: 3 }, color: this.palette.accent })
        } else {
          Column() {
            this.buildRichText(block.runs, 12.5, this.palette.textSecondary, false)
          }
          .width('100%')
        }
      }, (block: MdBlock, idx: number) => `${idx}_${block.kind}_${block.codeText.length}_${block.runs.length}`)
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }
}
