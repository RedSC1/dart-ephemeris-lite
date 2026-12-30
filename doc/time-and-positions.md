# 时间与天体位置

[中文](time-and-positions.md) | [English](time-and-positions.en.md) · [文档首页](README.md)

## 可运行示例

[positions.dart](https://github.com/RedSC1/dart-ephemeris-lite/blob/main/example/positions.dart)

```sh
dart run example/positions.dart
```

<!-- example: example/positions.dart -->
```dart
import 'package:ephemeris_lite/ephemeris_lite.dart';

void main() {
  final time = JulianTime.fromTT(2451545.0);
  final geometric = planetHeliocentricState(
    Planet.mars,
    time.jdTT,
    accuracy: Accuracy.mid,
  );
  print('Heliocentric J2000 [AU]: ${geometric.position}');
  print('Analytic velocity [AU/day]: ${geometric.velocity}');
  final apparent = apparentBodyState(
    SkyBody.mars,
    time.jdTT,
    options: const ApparentOptions(
      frame: SkyFrame.trueOfDate,
      accuracy: Accuracy.accurate,
    ),
  );
  print('Apparent longitude [deg]: ${apparent.longitudeDeg}');
  print('Longitude rate [deg/day]: ${apparent.longitudeSpeedDegPerDay}');
}
```

## 先确定时间尺度

固定时区的农历归日从 1972 年起采用 UTC 加时区偏移。自名义 UTC JD 不早于
`CalendarOptions.utcBoundaryEndJd` 的第一个当地午夜起改用 UT1 加同一偏移，不再切回。
切换日期很晚时，最后一个 UTC 日可能跨越多个 UT1 日，过渡月可能不足 29 个民用日期。请使用实际返回的月长。
每个午夜只按一种口径判定，避免切换时日期倒退。气朔表的 `assignedCivilDayNumber`
遵循历法日界，`localCivilDayNumber` 仍对应钟表日期。此规则不改变通用时间转换、
平太阳时日界或历史历书指定的日期。

使用 `ZonedTime` 表达固定时区民用时间，再转换为 `JulianTime`。几何位置、视位置和通用天象搜索使用 `jdTT`；农历瞬时转换和地平坐标接收 `jdUT1`。固定时区归日内部使用 UTC 加钟表偏移，平均太阳经度日界使用 UT1 加经度时差。历史历书的指定日保持不变。不要把两个裸数字混用。

已有 `ZonedTime` 时可直接调用 `clock.toZonedTime(480)` 或 `clock.toUtc()`，两者保持同一物理瞬间，无需先转成 `JulianTime`。固定偏移不应用夏令时规则。

`JulianTime.fromTT` 与 `fromUT1` 使用内置 ΔT 换算；`fromUTC` 使用历史 TAI−UTC
数据先求 TT，再由 ΔT 求 UT1；`fromValues` 可提供外部 TT、UT1 与 ΔT（秒），
三个值必须一致。1960～1971 年采用历史 UTC 频率调整，1972 年起采用 IERS 闰秒
阶梯，1960 年以前回退到 `UTC≈UT1`。`JulianTime` 同时公开 `jdTT`、`jdUT1`、
`jdUTC` 和 `deltaTSeconds`。

当前闰秒表同步至 IERS Bulletin C 72（2026-07），有效期至 2027-06-28；更新前
沿用最后已知的 `TAI−UTC=37s`。包内不携带 `finals2000A` 等每日 EOP，因此由
ΔT 得到的是估算 UT1，不是毫秒级 DUT1 服务。

ΔT 年表中 1962～2025 年的年度控制点由 IERS 20 C04 每日 UT1−UTC 在各年
1 月 1 日的值换算。包只保存年度控制点，不携带完整 C04 文件，所以年内结果仍是
紧凑插值估算。

历史 ΔT 在 1953 年以前采用 DE441 潮汐加速度 −25.936″/世纪² 修正，1950～1953 年平滑衔接至年度控制点；2026 年前的年表及插值不变。未来接 2026-12-17 IERS Bulletin A 短期预测节点，再用 200 年 Hermite 曲线过渡至含 1500 年与 18.613 年周期项的长期模型。日期参考系使用 Vondrák 2011 自身的平黄赤交角配合 IAU 2000B 章动，恒星时使用同一参考系的 CIO／EO（GAST = ERA − EO）。详见[内核同步验证](native-core-sync.md)。

`DateTime` 按时间戳导入，不重新解释其年月日。民用字段采用混合儒略历／格里高利历，1582-10-15 切换，年 0 表示公元前 1 年。需要验证日期时用 `ZonedTime`；底层 `julianDay` 允许日字段溢出归一化。

## 几何位置与视位置

| 结果 | 中心／坐标系 | 单位 |
| --- | --- | --- |
| `earthState`、`planetHeliocentricState` | 日心，J2000 平黄道／平春分点 | AU、AU/day |
| `moonState` | 地心，同上 | km、km/day |
| `moonHeliocentricState`、`embState` | 日心，同上 | AU、AU/day |
| `apparentBodyPosition`、`apparentBodyState` | 地心，选定的黄道／赤道参考系 | 角度为度，距离 AU；速度为度/day、AU/day |

几何速度由级数解析求导；视位置速度是完整修正链的差分。单位方向接口返回无量纲向量及其每日导数，不是线速度。

`SkyFrame.j2000` 是 J2000 平黄道／平春分点，不是 ICRS；`meanOfDate` 为日期平参考系；`trueOfDate` 为日期真参考系。视位置默认启用光行时、光行差和太阳引力偏折，不含多天体偏折或 Shapiro 延迟。

## 三档精度与范围

位置默认 `Accuracy.accurate`，三档使用离线准备的系数前缀。这里的“全量”指本包发布系数，不是完整 VSOP2013/ELP 理论原表。没有全局可变精度设置。

常规模型目标区间约为 −6000～10000 年，但不同天体与年代的误差并不相同；不应把可计算范围当作统一精度保证。冥王星代表其系统质心，推荐区间为 1600～2200，区间外为粗略模型和平滑过渡。未来 ΔT 包含实验性拟合。

气朔三档还改变模型和求解流程，详见[气朔与太阳时](qi-shuo-solar-time.md)。
