<div align="center">

<h1>ipcoh</h1>

<a href="https://github.com/OpenXiRang/xrspec"><img alt="spec" src="https://img.shields.io/badge/spec-v2.0.0-4C6A92?style=flat-square"></a>
<img alt="layer" src="https://img.shields.io/badge/layer-L4-2E3440?style=flat-square">
<a href="LICENSE-MIT"><img alt="MIT" src="https://img.shields.io/badge/MIT-5E81AC?style=flat-square"></a>
<a href="LICENSE-APACHE"><img alt="Apache-2.0" src="https://img.shields.io/badge/Apache--2.0-6D8CB5?style=flat-square"></a>
<a href="LICENSE-MULAN"><img alt="MulanPSL-2.0" src="https://img.shields.io/badge/MulanPSL--2.0-8FC6D6?style=flat-square"></a>

<sub>Cache · Coherency · Isolation — Caches, MSI coherence directory, IOMMU, and IOPMP. (4 packages).</sub>

</div>

<hr>

<h3>Packages</h3>

<div align="center">
<table>
<tr><th align="center" valign="middle"><small><small>Package</small></small></th><th align="center" valign="middle"><small><small>Maturity</small></small></th><th align="center" valign="middle"><small><small>Summary</small></small></th></tr>
<tr><td align="center" valign="middle"><small><small><code>cache</code></small></small></td><td align="center" valign="middle"><small><small><code>simulated</code></small></small></td><td align="center" valign="middle"><small><small>Configurable N-way set-associative L1/L2/L3 cache with FIFO/PLRU/LRU/Random replacement, write-back/write-through, Hsiao SECDED ECC, and Zicbom.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>cohdir</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>Parameterized MSI directory home node enforcing SWMR invariants over CohIf semantics.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>iommu</code></small></small></td><td align="center" valign="middle"><small><small><code>simulated</code></small></small></td><td align="center" valign="middle"><small><small>IOMMU/SMMU DMA address translation unit with IOTLB, fault queue, and invalidation.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>iopmp</code></small></small></td><td align="center" valign="middle"><small><small><code>simulated</code></small></small></td><td align="center" valign="middle"><small><small>RISC-V IOPMP checker with TOR/NA4/NAPOT matching, RRID filtering, sticky lock bits, and violation capture.</small></small></td></tr>
</table>
</div>

<h3>Verify</h3>

```console
$ xirang lint <package>
$ xirang test <package>
```

<hr>

<h3>License</h3>

Licensed under [MIT](LICENSE-MIT), [Apache-2.0](LICENSE-APACHE), or [MulanPSL-2.0](LICENSE-MULAN).
