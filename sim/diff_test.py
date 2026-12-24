import sys

def run_diff_test(golden_file, pipeline_file):
    print("==================================================")
    print("🚀 开始 CPU 自动化对比验证 (Diff Test)...")
    print(f"📁 Golden Model: {golden_file}")
    print(f"📁 Pipeline DUT: {pipeline_file}")
    print("==================================================\n")

    try:
        with open(golden_file, 'r') as f1, open(pipeline_file, 'r') as f2:
            golden_lines = [line.strip() for line in f1.readlines() if line.strip()]
            pipeline_lines = [line.strip() for line in f2.readlines() if line.strip()]
    except FileNotFoundError as e:
        print(f"❌ 错误：找不到文件！ {e}")
        return

    min_len = min(len(golden_lines), len(pipeline_lines))
    error_found = False

    # 逐行大比拼
    for i in range(min_len):
        if golden_lines[i] != pipeline_lines[i]:
            print("❌ 🚨 发现不一致 (Bug 抓获) 🚨 ❌")
            print(f"-> 错误发生在第 {i+1} 条有效指令处！\n")
            
            # 打印案发现场上下文 (前后各 2 条指令)
            start_idx = max(0, i - 2)
            end_idx = min(min_len, i + 3)
            
            print("【执行轨迹对比】:")
            print(f"{'指令序号':<10} | {'Golden (官方单周期)':<30} | {'Pipeline (你的流水线)':<30}")
            print("-" * 75)
            
            for j in range(start_idx, end_idx):
                prefix = ">> 错误 >>" if j == i else "          "
                print(f"{prefix:<10} | {golden_lines[j]:<30} | {pipeline_lines[j]:<30}")
            
            error_found = True
            break

    if not error_found:
        if len(golden_lines) != len(pipeline_lines):
            print("⚠️ 警告：两边没报错，但执行的指令总条数不一样！")
            print(f"Golden 跑了 {len(golden_lines)} 条, Pipeline 跑了 {len(pipeline_lines)} 条。")
            print("可能是仿真超时时间设置得不一样，或者某一边死循环了，或者可以由此估计cpi。")
        else:
            print("✅ 🎉 完美通过！你的流水线执行逻辑与官方单周期 100% 一致！ 🎉 ✅")

if __name__ == "__main__":
    # 使用方法：python diff_test.py trace_golden.txt trace_pipeline.txt
    if len(sys.argv) == 3:
        run_diff_test(sys.argv[1], sys.argv[2])
    else:
        # 如果不传参数，默认找这两个文件名
        run_diff_test("trace_golden.txt", "trace_pipeline.txt")