# Keep torch.load's weights-only mode and allow the one config class UniRig's own skin checkpoint
# (Hugging Face VAST-AI/UniRig) pickles, instead of turning weights-only off.
try:
    import box, torch
    torch.serialization.add_safe_globals([box.Box, box.box.Box])
except Exception:
    pass
