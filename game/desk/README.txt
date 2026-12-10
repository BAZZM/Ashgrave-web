Desktop-only assets. Everything here goes into the desktop add-on (desk_<hash>.wasm), never the core pack.
Load with Run.desk("res://desk/..."), which returns null on the phone tier; draw the phone version then.
See docs/PERF_BUDGET.md, "Tier-aware assets".
