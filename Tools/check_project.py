"""Validate BemoPlay.xcodeproj/project.pbxproj: OpenStep plist syntax plus dangling references.

Xcode reports only "the project is damaged", so this catches the mistakes that
actually happen (a missing semicolon, an unquoted value with a space, a build
file pointing at an object that does not exist) before a CI round trip.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
text = open(os.path.join(ROOT, "BemoPlay.xcodeproj", "project.pbxproj"), encoding="utf-8").read()

def tokens(s):
    i, n = 0, len(s)
    while i < n:
        c = s[i]
        if c in ' \t\r\n':
            i += 1
        elif s.startswith('/*', i):
            j = s.index('*/', i) + 2
            i = j
        elif s.startswith('//', i):
            j = s.index('\n', i)
            i = j
        elif c in '{}()=;,':
            yield c
            i += 1
        elif c == '"':
            j = i + 1
            buf = []
            while s[j] != '"':
                if s[j] == '\\':
                    buf.append(s[j:j+2]); j += 2
                else:
                    buf.append(s[j]); j += 1
            yield ('str', ''.join(buf))
            i = j + 1
        else:
            j = i
            while j < n and s[j] not in ' \t\r\n{}()=;,"':
                j += 1
            yield ('str', s[i:j])
            i = j

class P:
    def __init__(self, s):
        self.t = list(tokens(s)); self.i = 0
    def peek(self): return self.t[self.i] if self.i < len(self.t) else None
    def next(self):
        v = self.t[self.i]; self.i += 1; return v
    def value(self):
        tok = self.peek()
        if tok == '{':
            return self.dictionary()
        if tok == '(':
            return self.array()
        if isinstance(tok, tuple):
            self.next(); return tok[1]
        raise SyntaxError(f'unexpected token {tok!r} at {self.i}')
    def dictionary(self):
        self.next()  # {
        d = {}
        while self.peek() != '}':
            key = self.next()
            if not isinstance(key, tuple):
                raise SyntaxError(f'bad key {key!r} at {self.i}')
            eq = self.next()
            if eq != '=':
                raise SyntaxError(f'expected = after {key} at {self.i}, got {eq!r}')
            d[key[1]] = self.value()
            sep = self.next()
            if sep != ';':
                raise SyntaxError(f'missing semicolon after key {key[1]!r} at token {self.i} (got {sep!r})')
        self.next()
        return d
    def array(self):
        self.next()  # (
        out = []
        while self.peek() != ')':
            out.append(self.value())
            if self.peek() == ',':
                self.next()
            elif self.peek() != ')':
                raise SyntaxError(f'expected , or ) at {self.i}, got {self.peek()!r}')
        self.next()
        return out

p = P(text)
root = p.value()
print("parsed OK; top-level keys:", list(root.keys()))
objs = root['objects']
print("objects:", len(objs), "rootObject:", root['rootObject'])
missing = []
for key, value in objs.items():
    for field, fv in value.items():
        if isinstance(fv, str) and re.fullmatch(r'[0-9A-F]{24}', fv) and fv not in objs:
            missing.append((key, field, fv))
        if isinstance(fv, list):
            for item in fv:
                if isinstance(item, str) and re.fullmatch(r'[0-9A-F]{24}', item) and item not in objs:
                    missing.append((key, field, item))
print("dangling references:", missing[:5], "count", len(missing))
sys.exit(1 if missing else 0)
