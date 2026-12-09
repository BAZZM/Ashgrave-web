"""Local stand-in for the two flash_attn entry points UniRig uses, written on PyTorch's scaled_dot_product_attention
(same maths, no CUDA extension to build on Windows). Not the flash-attn package."""
import torch
import torch.nn.functional as F

__version__ = "0.0-local-shim"


def flash_attn_varlen_qkvpacked_func(qkv, cu_seqlens, max_seqlen, dropout_p=0.0, softmax_scale=None, causal=False, **kw):
    # qkv: (total, 3, heads, dim); sequences are the slices cu_seqlens[i]:cu_seqlens[i+1]
    out = torch.empty(qkv.shape[0], qkv.shape[2], qkv.shape[3], dtype=qkv.dtype, device=qkv.device)
    cu = cu_seqlens.tolist()
    for a, b in zip(cu[:-1], cu[1:]):
        q, k, v = (qkv[a:b, i].transpose(0, 1)[None] for i in range(3))  # (1, heads, len, dim)
        o = F.scaled_dot_product_attention(q, k, v, dropout_p=dropout_p, is_causal=causal, scale=softmax_scale)
        out[a:b] = o[0].transpose(0, 1)
    return out
