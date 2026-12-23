#!/usr/bin/env python3
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from latex_unicode import latex_to_unicode

SEP = "\x1f"
data = sys.stdin.read()
sys.stdout.write(SEP.join(latex_to_unicode(part) for part in data.split(SEP)))
