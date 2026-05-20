# 倾斜 Wien Filter 飞行管模型开发日志

项目目录：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter
```

MATLAB 安装目录：

```text
D:\programfiles\Matlab\MATLAB_PROGRAMFILES\bin
```

当前 MATLAB 版本：

```text
MATLAB 24.2.0.2712019 (R2024b)
```

## 2026-05-19：确认 MATLAB 接入

### 目标

确认 Codex 能否调用用户本地 MATLAB，用于后续建模和脚本验证。

### 操作

检查 MATLAB 可执行文件：

```text
D:\programfiles\Matlab\MATLAB_PROGRAMFILES\bin\matlab.exe
```

沙盒内直接运行版本查询时出现：

```text
Fatal Startup Error:
System Error: File system inconsistency
```

判断为 MATLAB 启动阶段访问配置、许可证或缓存目录时受沙盒限制影响。

### 结果

经授权在沙盒外运行：

```powershell
& 'D:\programfiles\Matlab\MATLAB_PROGRAMFILES\bin\matlab.exe' -batch "disp(version);"
```

成功输出：

```text
24.2.0.2712019 (R2024b)
```

后续 MATLAB 批处理测试均采用 `matlab.exe -batch`。

## 2026-05-19：读取并理解说明图

### 用户提供的说明图目录

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\illustrate
```

包括：

```text
图1.jpg
图2.jpg
图3.jpg
图4.jpg
图5.jpg
```

### 已确认的几何和物理设定

- 飞行管是长方体中空管，可视为倾斜放置的 Wien velocity filter。
- `Y'` 为飞行管轴向，入口指向出口。
- `Z'` 为上下极板方向，向上为正。
- `X'` 方向无约束，因此第一版模型简化为二维 `Y'Z'` 问题。
- 粒子从入口几何中心出发。
- 粒子在实验室系中沿水平 `+Y` 方向进入。
- 飞行管长度为 `L`。
- 飞行管内部竖直开口高度为 `d1`。
- 检测器位于出口中心，入口直径为 `d2`。
- 不考虑重力。
- 电场和磁场在飞行管内视为匀强场。

### 关键用户确认

1. `d2` 是检测器直径，出口判据应为：

```text
|z'_exit| <= d2/2
```

2. `E` 是带符号变量：

```text
E > 0：上极板高电位，电场从上向下，即 -Z'
E < 0：下极板高电位，电场从下向上，即 +Z'
```

3. `B` 的正方向按物理效果定义：

```text
当 q > 0 且 v_y' > 0 时，B > 0 使 F_B,z' > 0。
```

4. 必须检查全过程不碰上下极板：

```text
|z'(t)| <= d1/2
```

5. 检测器只看二维竖直方向孔径，忽略 `X'` 方向限制。

## 2026-05-19：建立第一版物理模型

### 初速度

粒子动能完全来自加速电势差：

```text
1/2*m*v0^2 = q*U
v0 = sqrt(2*q*U/m)
```

### 初始速度在飞行管坐标系中的分量

当 `theta` 为图示正方向时：

```text
v_y'(0) = v0*cos(theta)
v_z'(0) = -v0*sin(theta)
```

### 运动方程

定义：

```text
omega = q*B/m
aE = q*E/m
```

在用户确认的 `B` 正方向约定下：

```text
dv_y'/dt = -omega*v_z'
dv_z'/dt =  omega*v_y' - aE
```

### 通过判据

一个候选参数有效，当且仅当：

```text
1. 存在 t_exit，使 y'(t_exit)=L；
2. t_exit > 0；
3. 到达出口前轴向运动没有反向回退；
4. 全程 |z'(t)| <= d1/2；
5. 出口 |z'_exit| <= d2/2。
```

## 2026-05-19：编写建模需求文档

新建：

```text
wien_filter_model_requirements.md
```

内容包括：

- 建模目标；
- 几何结构和坐标系；
- 初速度计算；
- 电场符号约定；
- 磁感应强度方向约定；
- 检测器孔径判据；
- 飞行管避壁判据；
- 解析运动公式；
- 第一版数值求解策略；
- MATLAB UI 需求；
- 后续扩展方向。

该文档后来同步保存至：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\wien_filter_model_requirements.md
```

## 2026-05-19：实现 MATLAB 第一版

### 文件

```text
wien_filter_solve_b_range.m
wien_filter_b_range_ui.m
```

### 第一版功能

用户输入：

```text
m, q, U, L, d1, d2, theta, E
```

并设置：

```text
B_min, B_max, Scan samples
```

程序输出能够使粒子通过飞行管并进入检测器的 `B` 区间。

### 求解策略

1. 在 `[B_min, B_max]` 中均匀扫描 `B`。
2. 对每个 `B` 求真实出口时间 `y'(t_exit)=L`。
3. 检查全过程避壁。
4. 检查出口是否进入检测器半孔径 `d2/2`。
5. 找出连续有效区间。
6. 用二分法细化有效/无效边界。
7. UI 中显示区间和代表轨迹。

### 默认演示参数

为了首次打开 UI 时能看到有效轨迹，默认值设置为：

```text
m = 1.66053906660e-27 kg
q = 1.602176634e-19 C
U = 1000 V
L = 0.5 m
d1 = 0.02 m
d2 = 0.004 m
theta = 2 deg
E = 1000 V/m
B_min = 0 T
B_max = 0.02 T
Scan samples = 1200
```

### MATLAB 验证结果

MATLAB 批处理验证得到：

```text
B = [0.00283594603147, 0.00298230239623] T
center = 0.00290912421385 T
z_exit = -9.36941946e-07 m
max|z| = 0.00436648859 m
t_exit = 1.13679396e-06 s
```

该结果与用户物理预期高度接近。

## 2026-05-20：同步 MATLAB 文件到项目目录

用户要求将文档和 `.m` 文件保存到：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter
```

已同步：

```text
wien_filter_model_requirements.md
wien_filter_solve_b_range.m
wien_filter_b_range_ui.m
```

并确认目标目录中文件存在。

## 2026-05-20：解释 `Scan samples`

用户询问 UI 中默认 `1200` 的 `Scan samples` 是什么变量。

说明：

```text
Scan samples 不是物理变量，而是数值搜索参数。
```

它表示在 `[B_min, B_max]` 内初步均匀扫描多少个候选 `B` 点。

结论：

- 数值越大，越不容易漏掉窄有效区间，但计算更慢。
- 数值越小，计算更快，但可能漏解。
- 边界精度主要由后续二分细化决定。

## 2026-05-20：编写第一版避坑记录

新建并同步：

```text
matlab_model_development_pitfalls.md
```

记录内容包括：

- MATLAB 沙盒启动问题；
- 工作目录和项目目录不同步问题；
- `d2` 是直径不是半径；
- `E` 是带符号变量；
- `B` 正方向容易与叉乘符号混淆；
- 必须检查全过程不碰壁；
- `Scan samples` 不是物理变量；
- 默认参数不一定有解；
- `B=0` 附近需要特殊处理；
- 出口时间必须由 `y'(t)=L` 求出；
- MATLAB UI 布局写法；
- `checkcode` 中文乱码；
- 当前模型边界。

## 2026-05-20：分析 Python 版本与 MATLAB 版本不一致

### 用户提供 Python 版本

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\Python version\wien_filter_calculator.py
```

同目录还有：

```text
DEV_LOG.md
```

### 用户问题

Python 版本在与 MATLAB 完全相同的参数下，判断：

```text
没有任何 B 能使粒子通过飞行管；
粒子会撞到极板。
```

### 源码检查发现的问题

Python 原版运动方程为：

```python
ay = (q * vz * B) / m
az = (-q * E - q * vy * B) / m
```

该符号会让 `B > 0` 对正电荷沿 `+Y'` 运动时产生负的 `Z'` 向磁力，与本项目约定相反。

Python 原版还使用：

```python
t_flight = L / vy0
```

这没有求真实出口时间。

边界细化时只看：

```python
abs(result['z_exit']) - d2 / 2
```

没有完整使用避壁和检测器组合判据。

### 数值对照

使用 MATLAB 可行中心值：

```text
B = 0.00290912421385 T
```

Python 原版正 `B`：

```text
passed = False
hit_plate = True
z_exit = -0.1584508 m
z_max = 0.1584508 m
```

Python 原版负 `B`：

```text
passed = True
hit_plate = False
z_exit ≈ 3.15e-05 m
z_max ≈ 0.004366489 m
```

该测试证明主要问题是 Python 版磁场符号反了。

## 2026-05-20：修正 Python 版本

### 目标文件

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\Python version\wien_filter_calculator.py
```

### 修改 1：导入 `solve_ivp`

修改为：

```python
from scipy.integrate import odeint, solve_ivp
```

### 修改 2：修正磁场力符号

修改为：

```python
ay = -(q * vz * B) / m
az = (q * vy * B - q * E) / m
```

### 修改 3：使用真实出口事件

在 `solve_trajectory()` 中使用 `solve_ivp` 事件：

```python
def exit_event(t, state):
    return state[0] - L

exit_event.terminal = True
exit_event.direction = 1
```

求出真实：

```text
t_exit
```

再在 `0 <= t <= t_exit` 内采样轨迹。

### 修改 4：边界精化改为完整通过判据

在 `find_b_range()` 中新增：

```python
def candidate_passes(b, samples=300):
    result = self.physics.solve_trajectory(...)
    return result['passed']
```

并用布尔二分方式细化有效/无效交界。

## 2026-05-20：Python 修正版验证

### 单点验证

目标目录中的 Python 修正版在同样参数下输出：

```text
passed True
hit_plate False
z_exit -9.369428239112748e-07
z_max 0.004366488588645807
t_exit 1.1367939617354703e-06
```

与 MATLAB：

```text
z_exit = -9.36941946e-07 m
max|z| = 0.00436648859 m
t_exit = 1.13679396e-06 s
```

一致。

### 区间验证

Python 修正版返回：

```text
B = [0.002835946035, 0.002982302393] T
```

MATLAB 返回：

```text
B = [0.00283594603147, 0.00298230239623] T
```

一致。

### 额外注意

对目标目录脚本运行 `py_compile` 时，因为沙盒不允许写入：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\Python version\__pycache__
```

出现权限错误。使用：

```powershell
python -B
```

禁止写字节码后，可以正常导入和运行目标脚本。

## 当前文件状态

项目目录当前核心文件：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\wien_filter_model_requirements.md
D:\Work\GCIB\Matlab_model_for_Wien_Filter\matlab_model_development_pitfalls.md
D:\Work\GCIB\Matlab_model_for_Wien_Filter\wien_filter_development_log.md
D:\Work\GCIB\Matlab_model_for_Wien_Filter\wien_filter_solve_b_range.m
D:\Work\GCIB\Matlab_model_for_Wien_Filter\wien_filter_b_range_ui.m
D:\Work\GCIB\Matlab_model_for_Wien_Filter\Python version\wien_filter_calculator.py
```

## 后续建议

1. 后续新增功能时，先更新 `wien_filter_model_requirements.md`。
2. 每次修正代码后，把验证结果追加到本开发日志。
3. 如果 MATLAB 与 Python 再次不一致，优先检查：
   - `B` 正方向；
   - `E` 符号；
   - `d2/2` 判据；
   - 是否求真实出口时间；
   - 是否检查全过程避壁。
4. 下一步可考虑把 MATLAB 和 Python 的核心判据整理成同一套测试用例，避免后续迭代时再次出现符号漂移。
