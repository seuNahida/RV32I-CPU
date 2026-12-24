# JYD2025 RV32I Pipelined CPU

基于 SystemVerilog 实现的 **RISC-V RV32I 流水线处理器**（面向集创赛 / 数字孪生 FPGA 竞赛平台），支持 **Kintex-7** 与 **Artix-7** 双板卡部署，并附带单周期参考模型（Golden Model）与自动化 Trace 对拍工具。

---

## 核心特性

- **多级流水线架构（`pipeline_k7` 主线）**：
  - 完整实现 RV32I 基础整数指令集（含字节/半字/字访存 `store_ex` / `word_ex`）。
  - 数据冒险处理：多级前递单元（`forwardingUnit.sv`）+ Load-Use 停顿检测。
  - **动态分支预测**：内置 256 项 2-bit 饱和计数器 **BHT**（`BHT.sv`），支持 IF2 查表、ID 级预测重定向、EX2 级误预测恢复与表项更新。
  - **CSR 与中断/异常子系统**：实现 `CCTL` / `CSR_ALU` / `csr_file`，支持 `mstatus` / `mtvec` / `mscratch` / `mepc` / `mcause` / `mie` / `mip`、`mret` 及定时器中断（含 `mip[7]` 粘滞锁存修复、`timer_trap` 跳转优先级修复以及 flush/trap 期间 `perip_wen` 门控防误写）。
  - **性能统计**：内置周期与有效提交指令计数器（`perf_cycle_count` / `perf_instr_count`），便于仿真评估 CPI。
- **双板卡支持**：
  - **Kintex-7 (`xc7k325tffg900-2`)**：数字孪生竞赛平台，200 MHz 差分时钟输入，PLL 输出 100 MHz，64K 字 BRAM IROM/DRAM。
  - **Artix-7 (`xc7a35tfgg484-1`)**：黑鹰 A704 开发板，50 MHz 单端时钟输入，MMCM 输出 120 MHz，按片上资源裁剪为 32K 字 IROM / 16K 字 DRAM。
- **验证体系**：
  - 配套独立单周期参考处理器（`single_golden`）及 `sim/diff_test.py` 逐指令 Trace 对拍脚本。

---

## 目录结构

```text
JYD2025-RV32I-CPU/
├── README.md
├── scripts/
│   └── create_project.tcl       # Vivado 一键重建工程脚本（自动创建 IROM/DRAM/PLL IP）
├── rtl/
│   ├── pipeline_k7/             # 【主线】Kintex-7 流水线 CPU（含 BHT + CSR/外设修复）
│   │   ├── core/                # 处理器核 RTL（myCPU, BHT, ALU, CSR, Forwarding 等）
│   │   └── soc/                 # 外设与顶层（top, student_top, perip_bridge, uart, twin_controller 等）
│   ├── pipeline_a7/             # Artix-7 适配版流水线 CPU
│   │   ├── core/
│   │   └── soc/
│   └── single_golden/           # 单周期参考处理器（Golden Model）
│       ├── core/
│       └── soc/
├── sim/
│   ├── pipeline_k7/             # Kintex-7 流水线仿真平台（tb_myCPU, tb_top, tb_uart, csr_test）
│   ├── pipeline_a7/             # Artix-7 仿真平台（tb_myCPU, csr_tb, csr_unit_tb, run_sim.tcl）
│   ├── single_golden/           # 单周期仿真平台
│   └── diff_test.py             # 流水线 vs 单周期 Trace 自动化对拍脚本
├── xdc/
│   ├── kintex7_digital_twin.xdc # Kintex-7 (xc7k325tffg900-2) 引脚与时钟约束
│   └── artix7_a704.xdc          # Artix-7 (xc7a35tfgg484-1) 引脚与时钟约束
└── coe/                         # 指令/数据存储器初始化文件
    ├── test_src/                # 默认测试镜像
    ├── src0/                    # 竞赛测试集 0
    ├── src1/                    # 竞赛测试集 1
    ├── src2/                    # 竞赛测试集 2
    └── rv32i_cpu/               # 扩展测试镜像
```

---

## 快速恢复 Vivado 工程

本仓库不包含 Vivado 生成的 `.xpr` 及缓存产物，可通过 `scripts/create_project.tcl` 在 `build/` 目录下**一键重建完整工程**（自动导入 RTL、约束、仿真文件并生成 `IROM`、`DRAM`、`pll` 三个 IP 核）。

### 命令行方式（推荐）

在仓库根目录下执行：

```bash
# 1. 重建 Kintex-7 主线流水线工程（默认使用 coe/test_src）
vivado -mode gui -source scripts/create_project.tcl -tclargs k7

# 2. 指定测试集（可选：test_src / src0 / src1 / src2 / rv32i_cpu）
vivado -mode gui -source scripts/create_project.tcl -tclargs k7 src2

# 3. 重建 Artix-7 开发板工程（默认使用 coe/src2）
vivado -mode gui -source scripts/create_project.tcl -tclargs a7

# 4. 重建单周期 Golden 参考工程（默认使用 coe/src0）
vivado -mode gui -source scripts/create_project.tcl -tclargs single
```

若仅需无界面批量创建工程，将 `-mode gui` 替换为 `-mode batch` 即可；生成的工程位于 `build/rv32i_<target>/`。

### Vivado GUI Tcl Console 方式

打开 Vivado，在底部 **Tcl Console** 中执行：

```tcl
cd d:/dev/ic_com_temp/JYD2025-RV32I-CPU
set argv [list k7 test_src]
set argc 2
source scripts/create_project.tcl
```

---

## 仿真与对拍验证

1. 分别重建 `single` 与 `k7` 工程，在 Vivado 中运行 `tb_myCPU` 仿真，导出单周期参考轨迹（`trace_golden.txt`）与流水线轨迹（`trace_pipeline.txt`）。
2. 运行对拍脚本检查逐条指令的 PC 与写回结果是否完全一致：

```bash
python sim/diff_test.py
```

---

## 目标配置一览

| Target | 器件型号 | 输入时钟 | PLL 输出频率 | IROM 规格 | DRAM 规格 |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `k7` | `xc7k325tffg900-2` | 200 MHz 差分 | 100 MHz | BRAM 32b × 65536 | BRAM 32b × 65536 (Byte WE) |
| `a7` | `xc7a35tfgg484-1` | 50 MHz 单端 | 120 MHz | BRAM 32b × 32768 | BRAM 32b × 16384 (Byte WE) |
| `single` | `xc7k325tffg900-2` | 200 MHz 差分 | 80 MHz | DistROM 32b × 4096 | DistRAM 32b × 65536 |
