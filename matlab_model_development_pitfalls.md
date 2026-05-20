# MATLAB Wien Filter 建模与脚本编写避坑记录

本文记录截至目前在倾斜放置 Wien filter 飞行管粒子运动模型中，编写 MATLAB 脚本、运行测试和整理物理模型时遇到的问题与处理方式，供后续迭代查阅。

## 1. MATLAB 命令行启动问题

### 现象

MATLAB 安装目录为：

```text
D:\programfiles\Matlab\MATLAB_PROGRAMFILES\bin
```

可以找到：

```text
D:\programfiles\Matlab\MATLAB_PROGRAMFILES\bin\matlab.exe
```

但在 Codex 默认沙盒环境中直接运行：

```powershell
& 'D:\programfiles\Matlab\MATLAB_PROGRAMFILES\bin\matlab.exe' -batch "disp(version);"
```

会报错：

```text
Fatal Startup Error:
std::exception::what: System Error: File system inconsistency
```

### 原因判断

这不像 MATLAB 脚本语法错误，而更像 MATLAB 启动阶段需要访问安装目录、用户配置目录、许可证缓存或临时目录时，被沙盒文件系统限制影响。

### 处理方式

需要用非沙盒授权方式运行 MATLAB 命令。授权后同样命令可以正常执行，确认版本为：

```text
MATLAB 24.2.0.2712019 (R2024b)
```

### 后续建议

后续凡是需要真实运行 MATLAB 的操作，例如：

- `-batch` 执行脚本；
- `checkcode` 静态检查；
- 参数扫描验证；
- UI 之外的批处理测试；

都应使用：

```powershell
& 'D:\programfiles\Matlab\MATLAB_PROGRAMFILES\bin\matlab.exe' -batch "..."
```

并注意该命令通常需要非沙盒授权。

## 2. 工作目录与最终保存目录不是同一个

### 现象

开发过程中的工作目录是 Codex 临时工作区：

```text
C:\Users\infin\Documents\Codex\2026-05-19\case-matlab-d-programfiles-matlab-matlab
```

但用户最终要求保存到项目目录：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter
```

### 踩坑点

如果只在 Codex 工作目录中生成文件，用户项目目录不会自动更新。

### 处理方式

目前已将以下文件复制到项目目录：

```text
wien_filter_model_requirements.md
wien_filter_solve_b_range.m
wien_filter_b_range_ui.m
```

### 后续建议

后续每次修改脚本或文档后，如果用户需要项目目录中的版本同步，必须再次复制到：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter
```

## 3. `d2` 是检测器直径，不是半径

### 早期歧义

用户最初描述中曾写：

```text
|Z'| < d2
```

这容易被理解为 `d2` 是半孔径。

### 已确认修正

`d2` 是检测器入口直径，因此二维判据应为：

```text
|z'_exit| <= d2/2
```

### 后续建议

所有文档、代码、UI 输出和图示都必须坚持：

```text
detector half aperture = d2/2
```

不能再写成 `|z'_exit| < d2`。

## 4. 电场 `E` 必须是带符号变量

### 容易误解处

最初可能会把 `E` 当作始终向下的正值大小。

### 用户确认后的约定

`E` 是带符号变量：

- `E > 0`：上极板电势高、下极板电势低，电场从上指向下，即沿 `-Z'`。
- `E < 0`：下极板电势高、上极板电势低，电场从下指向上，即沿 `+Z'`。

因此：

```text
E_vec = -E * zhat'
F_E,z' = -q*E
aE = q*E/m
```

运动方程中的电场项写为：

```text
dv_z'/dt = omega*v_y' - aE
```

### 后续建议

代码中输入的 `E` 不应强制为正，只应检查其为有限数值。

## 5. `B` 的方向最容易和叉乘符号混淆

### 歧义来源

图示中既有实验室坐标系，也有飞行管坐标系，而且 `X`、`Y`、`Z` 与 `X'`、`Y'`、`Z'` 存在旋转关系。若直接根据图中磁场箭头写叉乘方向，容易产生符号混乱。

### 用户最终确认

磁场方向始终选择为：正电荷粒子沿 `+Y'` 运动时，受到的洛伦兹力 `Z'` 分量为正。

因此第一版代码中采用物理效果定义：

```text
当 q > 0 且 v_y' > 0 时，B > 0 使 F_B,z' > 0。
```

对应方程为：

```text
F_B,y' = -q*B*v_z'
F_B,z' =  q*B*v_y'
```

即：

```text
dv_y'/dt = -omega*v_z'
dv_z'/dt =  omega*v_y' - aE
omega = q*B/m
```

### 后续建议

后续若要支持磁场反向，需要明确允许 `B` 为负，或另加一个磁场方向开关。当前第一版 UI 要求：

```text
B_min >= 0
B_max > B_min
```

## 6. 不能只检查出口位置，还必须检查全过程不碰壁

### 容易漏掉的问题

如果只检查出口：

```text
|z'_exit| <= d2/2
```

可能出现粒子中途已经撞到上下极板，但数学轨迹后来又回到出口孔径内的假阳性结果。

### 当前有效判据

必须同时满足：

```text
|z'(t)| <= d1/2, 0 <= y'(t) <= L
|z'_exit| <= d2/2
```

### 后续建议

任何求解变量范围的扩展版本，都应复用同一个轨迹有效性函数，避免只看出口点。

## 7. `Scan samples` 不是物理变量

### 说明

UI 中默认值为 `1200` 的 `Scan samples` 是数值搜索参数，不是物理模型中的第 10 个变量。

它表示在 `[B_min, B_max]` 中先均匀采样多少个候选 `B` 点。

### 影响

- 数值越大，越不容易漏掉很窄的有效区间，但计算更慢。
- 数值越小，计算更快，但可能漏解。

### 当前策略

第一步先粗扫，再对有效/无效边界做二分细化。因此 `Scan samples` 主要影响是否能发现有效区间，而不是最终边界精度。

### 后续建议

若怀疑有很窄的有效区间，应增大 `Scan samples`，或缩小 `[B_min, B_max]` 后局部扫描。

## 8. 默认物理参数不一定有解

### 现象

最初测试默认参数时使用了类似：

```text
theta = 5 deg
E = 1000 V/m
B in [0, 0.05] T
```

结果没有找到可行 `B` 区间。

这不是程序错误，而是该参数组合下粒子可能无法同时满足避壁和检测器孔径条件。

### 当前 UI 默认值

为了让用户首次打开 UI 能看到有效轨迹，默认值调整为：

```text
theta = 2 deg
E = 1000 V/m
B_min = 0 T
B_max = 0.02 T
Scan samples = 1200
```

测试得到可行区间约为：

```text
B = [0.00283594603147, 0.00298230239623] T
```

### 后续建议

没有解时应优先检查：

- `B` 搜索范围是否覆盖可行区；
- `theta` 是否过大；
- `d1` 是否过小；
- `d2` 是否过小；
- `E` 的方向和大小是否合适；
- `Scan samples` 是否太低。

## 9. 解析公式与 `B = 0` 需要分开处理

### 踩坑点

解析公式中有：

```text
omega = q*B/m
```

且位置公式包含 `1/omega`。当 `B = 0` 或非常接近 0 时，直接使用统一公式会导致除零或数值不稳定。

### 当前处理

代码中对 `abs(omega) < omegaTol` 单独使用无磁场公式：

```text
y'(t) = vy0*t
z'(t) = vz0*t - 0.5*aE*t^2
```

### 后续建议

任何重构都必须保留 `B = 0` 附近的特殊处理。

## 10. 出口时间不是固定时间，必须求 `y'(t)=L`

### 容易误解处

不能简单认为飞行时间为：

```text
t = L / v0
```

因为磁场会改变 `v_y'`，电场也会通过耦合间接影响轴向运动。

### 当前处理

对每个候选 `B`，程序先找第一个满足：

```text
y'(t_exit) = L
```

的正时间，并要求：

```text
v_y'(t_exit) > 0
```

如果在到达出口前出现轴向速度回退，则判定该候选无效。

### 后续建议

如果后续改用 ODE 求解，也应使用事件函数检测 `y'=L`，不能固定飞行时间。

## 11. MATLAB UI 编写时的布局兼容性

### 踩坑点

最初尝试在创建控件时直接传入类似布局选项对象，存在兼容性风险。

### 当前处理

UI 控件创建后再单独设置：

```matlab
label.Layout.Row = row;
label.Layout.Column = 1;

field.Layout.Row = row;
field.Layout.Column = 2;
```

这种方式更直接，也更适合 `uigridlayout`。

### 后续建议

后续 UI 控件尽量沿用当前写法，避免引入不必要的布局封装。

## 12. `checkcode` 输出可能出现中文乱码

### 现象

在 PowerShell 中运行 MATLAB `checkcode` 时，部分中文提示出现乱码。

但仍能判断提示位置和数量。例如求解器文件有 2 条提示，位置在动态数组增长处。

### 当前状态

UI 文件：

```text
checkcode ui messages: 0
```

求解器文件：

```text
checkcode solver messages: 2
```

这 2 条是动态数组增长性能提示，不影响功能运行。

### 后续建议

如果需要完全消除提示，可预分配结构体数组或改用临时 cell 收集后再合并。但当前版本优先保证代码清晰和功能正确。

## 13. 文件同步后需要确认目标目录

### 当前已确认的项目目录文件

项目目录中已有：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\wien_filter_model_requirements.md
D:\Work\GCIB\Matlab_model_for_Wien_Filter\wien_filter_solve_b_range.m
D:\Work\GCIB\Matlab_model_for_Wien_Filter\wien_filter_b_range_ui.m
```

本避坑记录也应保存为：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\matlab_model_development_pitfalls.md
```

### 后续建议

每次复制后，用 PowerShell 检查：

```powershell
Get-ChildItem -LiteralPath 'D:\Work\GCIB\Matlab_model_for_Wien_Filter'
```

确认目标目录中确实存在最新文件。

## 14. 当前第一版模型边界

第一版模型已经刻意简化，后续不要误以为它包含了以下因素：

- 不包含重力。
- 不包含边缘场。
- 不包含飞行管外漂移区。
- 不包含有限检测器深度。
- 不包含 `X'` 方向孔径限制。
- 不包含负电荷。
- 不包含磁场反向。
- 不包含空间电荷、碰撞、辐射损失。

这些不是 bug，而是当前版本的建模边界。后续要加入时，应先更新建模说明文档，再改 MATLAB 代码。

## 15. 推荐后续迭代顺序

建议后续按以下顺序推进：

1. 用用户真实参数检查第一版 `B` 区间求解结果。
2. 对照物理直觉检查轨迹方向是否合理。
3. 增加导出轨迹数据功能。
4. 将求解器泛化为“固定 8 个变量，求第 9 个变量范围”。
5. 再考虑边缘场、检测器距离、`X'` 孔径和负电荷等更复杂因素。

## 16. 当前可用启动命令

在 MATLAB 中运行 UI：

```matlab
addpath('D:\Work\GCIB\Matlab_model_for_Wien_Filter')
wien_filter_b_range_ui
```

在 PowerShell 中用 MATLAB 批处理运行示例时，可使用类似：

```powershell
& 'D:\programfiles\Matlab\MATLAB_PROGRAMFILES\bin\matlab.exe' -batch "addpath('D:\Work\GCIB\Matlab_model_for_Wien_Filter'); wien_filter_b_range_ui"
```

注意：在 Codex 环境中，真实运行 MATLAB 通常需要非沙盒授权。

## 17. Python 版本与 MATLAB 版本结果不一致的根因

### 现象

用户后来提供了 Python 版本：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\Python version\wien_filter_calculator.py
```

在与 MATLAB 完全相同的输入参数下，MATLAB 版本能够找到可行的 `B` 区间，而 Python 版本判断：

```text
不存在磁感应强度 B 能让粒子通过飞行管；
粒子会撞到飞行管极板。
```

### 根因

Python 原版的洛伦兹力符号与已经确认的物理约定相反。

Python 原版写法为：

```python
ay = (q * vz * B) / m
az = (-q * E - q * vy * B) / m
```

这代表正电荷沿 `+Y'` 运动且 `B > 0` 时，磁场力的 `Z'` 分量为负，即向下。

但本项目已经确认：

```text
B > 0 应保证正电荷沿 +Y' 运动时，洛伦兹力 Z' 分量为正。
```

因此正确写法应为：

```python
ay = -(q * vz * B) / m
az = (q * vy * B - q * E) / m
```

### 数值证据

使用 MATLAB 默认可行参数：

```text
m = 1.66053906660e-27 kg
q = 1.602176634e-19 C
U = 1000 V
L = 0.5 m
d1 = 0.02 m
d2 = 0.004 m
theta = 2 deg
E = 1000 V/m
B = 0.00290912421385 T
```

Python 原版在正 `B` 下得到：

```text
passed = False
hit_plate = True
z_exit = -0.1584508 m
z_max = 0.1584508 m
```

但将 Python 原版中的 `B` 改为 `-B` 后，反而得到：

```text
passed = True
hit_plate = False
z_exit ≈ 3.15e-05 m
z_max ≈ 0.004366489 m
```

这说明 Python 原版本质上是在用反向磁场。

## 18. Python 版本不能使用固定飞行时间 `L/vy0`

### 原始问题

Python 原版使用：

```python
t_flight = L / vy0
```

然后把该时间末端当作检测器出口位置。

### 为什么不准确

磁场会使 `v_y'` 与 `v_z'` 耦合，粒子轴向速度不是常数。即使初始估计为：

```text
t ≈ L / vy0
```

也必须重新求真实出口事件：

```text
y'(t_exit) = L
```

### 修正方式

Python 修正版使用 `scipy.integrate.solve_ivp` 的事件函数：

```python
def exit_event(t, state):
    return state[0] - L

exit_event.terminal = True
exit_event.direction = 1
```

先找到真实 `t_exit`，再在 `0 <= t <= t_exit` 之间重采样轨迹并判断：

```text
|z'(t)| <= d1/2
|z'_exit| <= d2/2
```

### 影响程度

固定时间不是导致“Python 判断撞板”的主因；主因是磁场符号反了。但若要与 MATLAB 输出的 `z_exit` 和 `t_exit` 精确一致，必须修正出口时间求法。

## 19. Python 区间边界细化不能只看 `z_exit`

### 原始问题

Python 原版边界细化时使用：

```python
return abs(result['z_exit']) - d2 / 2
```

这只看检测器孔径约束，没有完整考虑中途是否撞极板。

### MATLAB 版本逻辑

MATLAB 版本使用完整布尔判据：

```text
候选 B 有效，当且仅当：
1. 存在真实出口时间 y'(t_exit)=L；
2. 0 到 t_exit 全程不撞上下极板；
3. 出口落入检测器半孔径 d2/2；
4. 轴向运动没有发生反向回退。
```

### 修正方式

Python 修正版增加：

```python
def candidate_passes(b, samples=300):
    result = self.physics.solve_trajectory(...)
    return result['passed']
```

然后使用布尔二分方式细化有效/无效交界。

这样边界细化和 MATLAB 的 `evaluateCandidate()` 判据保持一致。

## 20. Python 版本修正后的验证结果

修正后的目标文件为：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\Python version\wien_filter_calculator.py
```

同样参数下，Python 修正版单点结果：

```text
passed True
hit_plate False
z_exit -9.369428239112748e-07
z_max 0.004366488588645807
t_exit 1.1367939617354703e-06
```

MATLAB 对应结果：

```text
z_exit = -9.36941946e-07 m
max|z| = 0.00436648859 m
t_exit = 1.13679396e-06 s
```

两者已在数值误差范围内一致。

Python 修正版区间搜索结果：

```text
B = [0.002835946035, 0.002982302393] T
```

MATLAB 对应区间：

```text
B = [0.00283594603147, 0.00298230239623] T
```

两者边界只存在数值积分和二分末位差异。

## 21. Python 运行环境的两个额外注意点

### 21.1 终端编码

在 PowerShell 中运行 Python 原版时，中文和特殊符号可能触发：

```text
UnicodeEncodeError: 'gbk' codec can't encode character
```

测试时可临时设置：

```powershell
$env:PYTHONIOENCODING='utf-8'
```

这只影响终端输出，不影响物理计算。

### 21.2 Matplotlib 缓存目录

在 Codex 沙盒中导入 `matplotlib` 可能提示：

```text
mkdir -p failed for path C:\Users\infin\.matplotlib
```

可临时设置：

```powershell
$env:MPLCONFIGDIR='C:\Users\infin\Documents\Codex\2026-05-19\case-matlab-d-programfiles-matlab-matlab'
```

这同样不影响物理计算，只是缓存目录权限问题。

## 22. Python 修正后的关键修改位置

目标文件：

```text
D:\Work\GCIB\Matlab_model_for_Wien_Filter\Python version\wien_filter_calculator.py
```

关键修改包括：

```python
from scipy.integrate import odeint, solve_ivp
```

```python
ay = -(q * vz * B) / m
az = (q * vy * B - q * E) / m
```

以及在 `solve_trajectory()` 中使用 `solve_ivp` 事件函数求：

```text
y'(t_exit) = L
```

并在 `find_b_range()` 中使用完整 `passed` 判据做布尔二分边界细化。

后续如果再出现 MATLAB/Python 结果不一致，优先检查：

1. 两边 `B` 的正方向定义是否一致；
2. 两边是否都使用真实出口时间；
3. 两边是否都检查全过程避壁；
4. `d2` 是否都按直径处理，即检测器半孔径为 `d2/2`；
5. 粗扫采样点数是否足够发现窄区间。
