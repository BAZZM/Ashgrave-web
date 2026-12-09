"""Cross-attention MHA with flash_attn's parameter names (Wq, Wkv, out_proj), so UniRig's skin checkpoint loads."""
import torch
import torch.nn as nn
import torch.nn.functional as F


class MHA(nn.Module):
    def __init__(self, embed_dim, num_heads, cross_attn=False, qkv_proj_bias=True, out_proj_bias=True, dropout=0.0,
                 softmax_scale=None, causal=False, **kw):
        super().__init__()
        assert cross_attn, "only the cross-attention form UniRig uses"
        self.embed_dim, self.num_heads = embed_dim, num_heads
        self.head_dim = embed_dim // num_heads
        self.softmax_scale, self.causal = softmax_scale, causal
        self.Wq = nn.Linear(embed_dim, embed_dim, bias=qkv_proj_bias)
        self.Wkv = nn.Linear(embed_dim, 2 * embed_dim, bias=qkv_proj_bias)
        self.out_proj = nn.Linear(embed_dim, embed_dim, bias=out_proj_bias)

    def forward(self, x, x_kv=None, **kw):
        b, n, _ = x.shape
        m = x_kv.shape[1]
        q = self.Wq(x).view(b, n, self.num_heads, self.head_dim).transpose(1, 2)
        kv = self.Wkv(x_kv).view(b, m, 2, self.num_heads, self.head_dim)
        k, v = kv[:, :, 0].transpose(1, 2), kv[:, :, 1].transpose(1, 2)
        o = F.scaled_dot_product_attention(q, k, v, is_causal=self.causal, scale=self.softmax_scale)
        return self.out_proj(o.transpose(1, 2).reshape(b, n, self.embed_dim))
