# iommu

RISC-V IOMMU / SMMU-class DMA address translation unit with IOTLB, permission fault queue, and invalidation.

## Registers

| Offset | Name | Description |
| :---: | :---: | :---: |
| 0x00 | `fctl` | Feature/mode control (`bit 0` enable translation, `0`=bypass) |
| 0x04 | `ipsr` | Interrupt pending status (`bit 0` fault queue pending, W1C) |
| 0x08 | `entry_idx` | IOTLB slot index |
| 0x0C | `entry_iova` | Guest IOVA page tag (`[31:12]`) + valid/R/W flags (`[2:0]`) |
| 0x10 | `entry_pa` | Host physical page (`[31:12]`) + `dev_id` (`[7:0]`) |
| 0x14 | `req_iova` | DMA probe IOVA (`[31:12]`) + `dev_id` (`[7:0]`) + `write` (`[8]`) |
| 0x18 | `rsp_pa` | Translated PA or `0` on fault |
| 0x1C | `fault_info` | Captured fault (`[0]` faulted, `[7:1]` cause, `[31:12]` page) |

