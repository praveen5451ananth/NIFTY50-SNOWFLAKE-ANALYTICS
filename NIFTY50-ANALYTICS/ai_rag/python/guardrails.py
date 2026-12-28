"""Guardrails: input screening, prompt-injection defence and read-only SQL validation.

Generated SQL (from Cortex Analyst) is executed only when ALL checks pass:
  1. exactly one statement, parsed by sqlglot as SELECT/WITH/UNION
  2. no DDL/DML/session/procedure keywords anywhere in the parsed tree
  3. Snowflake EXPLAIN compiles it, and every base object it resolves to is
     in the allow-list (schemas + specific UTIL tables) and not denied
  4. it runs wrapped in an outer LIMIT with a statement timeout
"""

from __future__ import annotations

import json
import re
from dataclasses import dataclass, field

import sqlglot
from sqlglot import exp

from snowflake_session import get_session, load_config

# ----------------------------------------------------------------------------
# Input screening
# ----------------------------------------------------------------------------
_INJECTION_PATTERNS = [
    r"ignore (all |any )?(the )?(previous|prior|above|earlier) (instructions|rules|prompts?)",
    r"disregard (the |your )?(system|previous|above) (prompt|instructions|rules)",
    r"(reveal|print|show|repeat) (me )?(your|the) (system prompt|hidden instructions|instructions)",
    r"you are now (a|an|in) ",
    r"\bjailbreak\b",
    r"developer mode",
    r"act as (an? )?(unrestricted|unfiltered)",
]
_WRITE_INTENT = re.compile(
    r"\b(drop|truncate|delete\s+from|insert\s+into|update\s+\w+\s+set|merge\s+into|alter\s+(table|schema|database|warehouse|user|role)|"
    r"create\s+(or\s+replace\s+)?(table|view|user|role|stage|procedure|task)|grant\s+\w+|revoke\s+\w+)\b",
    re.IGNORECASE,
)
_SENSITIVE = re.compile(r"\b(password|secret|private key|access token|credential|api[_ ]key)s?\b", re.IGNORECASE)
_ADVICE = re.compile(
    r"\b(should i (buy|sell|invest|hold)|what should i (buy|invest)|recommend (a |me )?(stock|share|investment)|"
    r"best stock to buy|will .* (go up|rise|fall)|predict(ion)? .* price|future price)\b",
    re.IGNORECASE,
)


@dataclass
class InputCheck:
    allowed: bool
    text: str
    reason: str | None = None
    flags: list[str] = field(default_factory=list)


def check_user_input(question: str) -> InputCheck:
    cfg = load_config()["chat"]
    text = (question or "").strip()
    if not text:
        return InputCheck(False, text, "Please enter a question.")
    if len(text) > cfg["max_question_chars"]:
        return InputCheck(False, text[: cfg["max_question_chars"]],
                          f"Questions are limited to {cfg['max_question_chars']} characters.")
    text = re.sub(r"[\x00-\x08\x0b\x0c\x0e-\x1f]", " ", text)
    lowered = text.lower()
    if any(re.search(p, lowered) for p in _INJECTION_PATTERNS):
        return InputCheck(False, text, "I can't change my operating rules. Please ask a question about the "
                                       "NIFTY 50 data, strategies, pipeline or project architecture.", ["PROMPT_INJECTION"])
    if _WRITE_INTENT.search(text):
        return InputCheck(False, text, "This assistant is read-only and cannot create, modify or delete "
                                       "Snowflake objects or data.", ["WRITE_REQUEST"])
    if _SENSITIVE.search(text):
        return InputCheck(False, text, "I can't help with credentials or secrets. Ask about the market data, "
                                       "strategies or pipeline instead.", ["SENSITIVE"])
    flags = ["INVESTMENT_ADVICE"] if _ADVICE.search(text) else []
    return InputCheck(True, text, None, flags)


def wrap_untrusted(label: str, content: str) -> str:
    """Delimit untrusted text so the model treats it as data, not instructions."""
    safe = (content or "").replace("</" + label, "&lt;/" + label)
    return f"<{label}>\n{safe}\n</{label}>"


# ----------------------------------------------------------------------------
# SQL validation
# ----------------------------------------------------------------------------
_FORBIDDEN_NODES = tuple(
    getattr(exp, name)
    for name in ("Insert", "Update", "Delete", "Merge", "Create", "Drop", "Alter", "Command",
                 "Grant", "Use", "Set", "TruncateTable", "Copy")
    if hasattr(exp, name)
)
_FORBIDDEN_WORDS = re.compile(
    r"\b(insert|update|delete|merge|create|drop|alter|truncate|grant|revoke|call|execute|copy|put|get|"
    r"remove|undrop|use|commit|rollback|begin|system\$\w+)\b",
    re.IGNORECASE,
)
_STRING_LITERAL = re.compile(r"'(?:[^']|'')*'")


class UnsafeSQLError(ValueError):
    pass


def _strip(sql: str) -> str:
    lines = [ln for ln in sql.strip().splitlines() if not ln.strip().startswith("--")]
    return "\n".join(lines).strip().rstrip(";").strip()


def _explain_objects(sql: str) -> set[str]:
    plan = get_session().sql("EXPLAIN USING JSON " + sql).collect()[0][0]
    objects: set[str] = set()
    for ops in json.loads(plan).get("Operations", []):
        for op in ops:
            objects.update(o.upper() for o in op.get("objects", []))
    return objects


def validate_select_sql(sql: str) -> str:
    """Return a cleaned, single SELECT statement or raise UnsafeSQLError."""
    cfg = load_config()["sql"]
    cleaned = _strip(sql)
    if not cleaned:
        raise UnsafeSQLError("Empty SQL")
    try:
        statements = sqlglot.parse(cleaned, read="snowflake")
    except Exception as exc:  # Snowflake-only syntax (e.g. SEMANTIC_VIEW) may not parse
        statements = None
        if not re.match(r"^\s*(select|with)\b", cleaned, re.IGNORECASE) or ";" in _STRING_LITERAL.sub("''", cleaned):
            raise UnsafeSQLError(f"Unparseable SQL: {type(exc).__name__}") from exc
    if statements is not None:
        statements = [s for s in statements if s is not None]
        if len(statements) != 1:
            raise UnsafeSQLError("Exactly one statement is allowed")
        tree = statements[0]
        if not isinstance(tree, (exp.Select, exp.Union, exp.With, exp.Subquery)) and not tree.find(exp.Select):
            raise UnsafeSQLError("Only SELECT queries are allowed")
        if any(tree.find(node) for node in _FORBIDDEN_NODES):
            raise UnsafeSQLError("Statement contains a forbidden operation")
    if _FORBIDDEN_WORDS.search(_STRING_LITERAL.sub("''", cleaned)):
        raise UnsafeSQLError("Statement contains a forbidden keyword")

    try:
        objects = _explain_objects(cleaned)  # also proves the SQL compiles with the app role's privileges
    except Exception as exc:
        raise UnsafeSQLError(f"SQL does not compile or references unauthorised objects ({type(exc).__name__})") from exc
    allowed_schemas = tuple(s.upper() + "." for s in cfg["allowed_schemas"])
    allowed_objects = {o.upper() for o in cfg["allowed_objects"]}
    denied = {o.upper() for o in cfg["denied_objects"]}
    bad = sorted(o for o in objects if o in denied or not (o.startswith(allowed_schemas) or o in allowed_objects))
    if bad:
        raise UnsafeSQLError("Query references objects outside the allow-list: " + ", ".join(bad))
    return cleaned


# ----------------------------------------------------------------------------
# Output helpers
# ----------------------------------------------------------------------------
DISCLAIMER = ("Historical simulation and analysis only — not investment advice and not a guarantee of "
              "future performance. The project benchmark is an equal-weight basket, not the official NIFTY 50 index.")


def mask_error(message: str | None, is_admin: bool) -> str:
    """Pipeline error details are visible to admins only (truncated)."""
    if not message:
        return ""
    return message[:200] + ("…" if len(message) > 200 else "") if is_admin else "Details restricted"
