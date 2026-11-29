/**
 * RagPassageLocator.ets — 从当前正文回取可核对的非向量命中原文
 * 路径: entry/src/main/ets/services/RagPassageLocator.ets
 * 职责: 只按已投票通道的词或签名找位置；不使用标题/摘要伪造正文命中。
 * 依赖: common（extractMathSignature）；不读库、不改变召回排序。
 */
import { extractMathSignature } from 'common';

export interface RagLocatedPassage {
  field: 'signature' | 'lexical';
  text: string;
}

const LEAD: number = 32;
const WINDOW: number = 160;

function originalWindow(body: string, at: number, length: number): string {
  const start: number = Math.max(0, at - LEAD);
  return body.substring(start, Math.max(start + WINDOW, at + length));
}

export function locateRagPassage(body: string, terms?: string[], signature?: string): RagLocatedPassage | undefined {
  if (signature !== undefined && signature.length > 0) {
    // 在原串定位（含空白与全角运算符），对整条算式复用同一个签名器验等；不按单个数字猜位置。
    const formula: RegExp = /两个\s*[\d零一二三四五六七八九十百千]+\s*的[和积]|[\d零一二三四五六七八九十百千]+(?:\s*(?:[+＋\-－—*＊×/／÷]|加|减|乘|除以)\s*[\d零一二三四五六七八九十百千]+)+|[\d零一二三四五六七八九十百千]+\s*的平方|[\d零一二三四五六七八九十百千]+/g;
    let found: RegExpExecArray | null = formula.exec(body);
    while (found !== null) {
      if (extractMathSignature(found[0]) === signature) {
        return { field: 'signature', text: originalWindow(body, found.index, found[0].length) };
      }
      found = formula.exec(body);
    }
  }
  if (terms !== undefined && terms.length > 0) {
    // 用原串上的正则索引，避免小写转换扩展 Unicode 字符后产生错误偏移。
    for (const term of terms) {
      if (term.length === 0) { continue; }
      const literal: string = term.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const found: RegExpExecArray | null = new RegExp(literal, 'i').exec(body);
      if (found !== null) {
        return { field: 'lexical', text: originalWindow(body, found.index, found[0].length) };
      }
    }
  }
  return undefined;
}
