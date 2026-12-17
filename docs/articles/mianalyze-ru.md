# Анализ множественной импутации с mianalyze()

[English](https://crow16384.github.io/kstools/articles/mianalyze.md) ·
**Русский**

![](mianalyze0.png)

\
[`library`](https://rdrr.io/r/base/library.html)`(`[`kstools`](https://crow16384.github.io/kstools/)`)`

## Введение

Пропущенные данные часто встречаются в клинических исследованиях,
наблюдательных исследованиях, регистрах и анализе реальных данных.
Распространённый способ работы с пропусками — **множественная
импутация** (МИ): создают несколько полных наборов данных, в каждом из
которых пропущенные значения заменены правдоподобными оценками.

После анализа каждого импутированного набора исследователь получает
оценку параметра и её стандартную ошибку. На заключительном шаге эти
результаты объединяют в единый статистический вывод. Этот этап называют
объединением оценок (pooling) или анализом МИ; его описал Рубин (1987).

Функция
[`mianalyze()`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)
в **kstools** реализует правила объединения Рубина и поправку на малую
выборку Барнарда — Рубина (1999). Она соответствует параметру `EDF=` в
SAS `PROC MIANALYZE`. Экспортируемый псевдоним
[`ks_mianalyze()`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)
предоставляет тот же интерфейс.

## Типичный процесс множественной импутации

1.  Создать $`m`$ импутированных наборов данных.
2.  Выполнить один и тот же анализ для каждого набора.
3.  Извлечь оценки параметра и стандартные ошибки.
4.  Объединить результаты по правилам Рубина.

Схематично это можно представить так:

%%{init: {"theme": "dark", "themeVariables": {"lineColor": "#94a3b8", "primaryTextColor": "#f8fafc"}}}%%\
flowchart TD\
    A(\[Исходные данные\])\
    B(\[Множественная импутация\])\
    D1\[Импутация 1\<br/\>Q₁, U₁\]\
    D2\[Импутация 2\<br/\>Q₂, U₂\]\
    D3\[Импутация 3\<br/\>Q₃, U₃\]\
    Ddots\[...\]\
    Dm\[Импутация m\<br/\>Qₘ, Uₘ\]\
    R{{Правила Рубина\<br/\>Объединение оценок и дисперсий}}\
    F(\[Общая оценка\<br/\>SE, ДИ, p-значение\])\
    A --\> B\
    B --\> D1\
    B --\> D2\
    B --\> D3\
    B --\> Ddots\
    B --\> Dm\
    D1 --\> R\
    D2 --\> R\
    D3 --\> R\
    Ddots --\> R\
    Dm --\> R\
    R --\> F\

## Правила Рубина

Пусть $`Q_i`$ — оценка по результатам импутации $`i`$, $`U_i`$ — её
дисперсия, а $`m`$ — количество импутаций.

### Объединённая оценка

``` math
\bar{Q} = \frac{1}{m} \sum_{i=1}^{m}Q_i
```

### Внутриимпутационная дисперсия

``` math
\bar{U} = \frac{1}{m} \sum_{i=1}^{m}U_i
```

Она отражает неопределённость, которая сохранялась бы и при отсутствии
пропущенных данных.

### Межимпутационная дисперсия

``` math
B = \frac{1}{m-1}\sum_{i=1}^{m}(Q_i-\bar{Q})^2
```

Большое значение указывает на существенную неопределённость, связанную с
пропусками.

### Полная дисперсия

``` math
T = \bar{U} + \left(1+\frac{1}{m}\right) B
```

Объединённая стандартная ошибка равна $`SE = \sqrt{T}`$.

## Относительное увеличение дисперсии

``` math
r = \frac{\left(1+\frac{1}{m}\right) B}{\bar{U}}
```

Малое значение означает, что пропуски мало влияют на дисперсию.

## Доля неопределённости из-за пропусков

При конечном числе степеней свободы Рубина $`v_m`$:

``` math
\hat\lambda = \frac{r + 2/(v_m + 3)}{r + 1}
```

Для асимптотического случая, когда $`v_m`$ считается бесконечным,
$`\hat\lambda = r/(r+1)`$. Эту величину интерпретируют как долю
неопределённости, обусловленную пропущенными данными.

| $`\lambda`$       | Интерпретация                       |
|-------------------|-------------------------------------|
| $`< 0.05`$        | Пренебрежимо малая неопределённость |
| $`0.05`$–$`0.20`$ | Незначительное влияние              |
| $`0.20`$–$`0.50`$ | Умеренное влияние                   |
| $`> 0.50`$        | Сильное влияние                     |

## Относительная эффективность

``` math
RE = \frac{1}{1 + \lambda/m}
```

Значение, близкое к 1, указывает, что дальнейшее увеличение числа
импутаций даст мало преимуществ.

## Степени свободы

### Формула Рубина (1987)

``` math
v_m = (m-1)\left(1+\frac{\bar{U}}{\left(1+m^{-1}\right)B}\right)^2
```

При небольшом $`m`$ и малой доле неопределённости значение $`v_m`$ может
быть очень большим.

### Ограничение асимптотических степеней свободы

Если в модели всего 40 остаточных степеней свободы, формула Рубина может
дать $`v_m = 500`$. Это превышает объём информации полного анализа и
может привести к чрезмерно узким доверительным интервалам.

## Поправка Барнарда — Рубина

Для малых выборок Барнард и Рубин (1999) предложили поправку. Пусть
$`v_0`$ — число степеней свободы анализа полных данных. Определим:

``` math
\gamma = \frac{(1 + m^{-1}) B}{T}
```

``` math
\hat{v}_{obs} = (1-\gamma)\, v_0\, \frac{v_0+1}{v_0+3}
```

Тогда скорректированное число степеней свободы:

``` math
v_m^* = \left(\frac{1}{v_m} + \frac{1}{\hat{v}_{obs}}\right)^{-1}
```

Эту поправку применяет SAS `PROC MIANALYZE` при заданном `EDF=`; в R она
доступна через `mianalyze(edf = ...)`.

## Простой пример

\
`est`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.345``, ``0.303``, ``0.298``, ``0.378``)`\
`err`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.056``, ``0.101``, ``0.099``, ``0.034``)`\
`out`` ``<-`` `[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(``est``, ``err``)`\
`out`

**Variance Information (4 Imputations)**

|  Between |   Within |    Total |      DF |
|---------:|---------:|---------:|--------:|
| 0.001426 | 0.006074 | 0.007856 | 58.2727 |

**Missing Data Diagnostics**

| Relative Increase in Variance | Fraction Missing Information | Relative Efficiency |
|---:|---:|---:|
| 0.293488 | 0.252131 | 0.940705 |

**Parameter Estimates (4 Imputations)**

| Estimate | Std Error |      LCL |      UCL |      DF |
|---------:|----------:|---------:|---------:|--------:|
|    0.331 |  0.088634 | 0.153597 | 0.508403 | 58.2727 |

**Hypothesis Test**

| Minimum | Maximum | Theta0 | Statistic |  PValue |
|--------:|--------:|-------:|----------:|--------:|
|   0.298 |   0.378 |      0 |  3.734455 | 0.00043 |

## Ручная проверка вычислений

\
`est`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.345``, ``0.303``, ``0.298``, ``0.378``)`\
`err`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.056``, ``0.101``, ``0.099``, ``0.034``)`\
\
`m`` ``<-`` `[`length`](https://rdrr.io/r/base/length.html)`(``est``)`\
`Qbar`` ``<-`` `[`mean`](https://rdrr.io/r/base/mean.html)`(``est``)`\
`Vw`` ``<-`` `[`mean`](https://rdrr.io/r/base/mean.html)`(``err``^``2``)`\
`Vb`` ``<-`` `[`var`](https://rdrr.io/r/stats/cor.html)`(``est``)`\
`Vt`` ``<-`` ``Vw`` ``+`` ``(``1`` ``+`` ``1`` ``/`` ``m``)`` ``*`` ``Vb`\
\
`manual`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``Estimate ``=`` ``Qbar``, Vw ``=`` ``Vw``, Vb ``=`` ``Vb``, Vt ``=`` ``Vt``, SE ``=`` `[`sqrt`](https://rdrr.io/r/base/MathFun.html)`(``Vt``)``)`\
`pooled`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``Estimate ``=`` ``out``$``Estimate``, Vw ``=`` ``out``$``Vw``, Vb ``=`` ``out``$``Vb``,`\
`            Vt ``=`` ``out``$``Vt``, SE ``=`` ``out``$``StdErr``)`\
[`rbind`](https://rdrr.io/r/base/cbind.html)`(``manual ``=`` ``manual``, mianalyze ``=`` ``pooled``)`\
`#>           Estimate        Vw       Vb       Vt         SE`\
`#> manual       0.331 0.0060735 0.001426 0.007856 0.08863408`\
`#> mianalyze    0.331 0.0060735 0.001426 0.007856 0.08863408`

## Разность между группами лечения

\
`est`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``-``2.8``, ``-``3.2``, ``-``2.5``, ``-``3.1``, ``-``2.9``)`\
`err`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``1.10``, ``1.15``, ``1.05``, ``1.18``, ``1.12``)`\
[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(``est``, ``err``)`

**Variance Information (5 Imputations)**

| Between |  Within |   Total |       DF |
|--------:|--------:|--------:|---------:|
|   0.075 | 1.25636 | 1.34636 | 895.1532 |

**Missing Data Diagnostics**

| Relative Increase in Variance | Fraction Missing Information | Relative Efficiency |
|---:|---:|---:|
| 0.071636 | 0.068925 | 0.986402 |

**Parameter Estimates (5 Imputations)**

| Estimate | Std Error |       LCL |       UCL |       DF |
|---------:|----------:|----------:|----------:|---------:|
|     -2.9 |  1.160328 | -5.177279 | -0.622721 | 895.1532 |

**Hypothesis Test**

| Minimum | Maximum | Theta0 | Statistic |   PValue |
|--------:|--------:|-------:|----------:|---------:|
|    -3.2 |    -2.5 |      0 | -2.499294 | 0.012622 |

Объединённая оценка — средняя разность между группами; стандартная
ошибка учитывает неопределённость модели и импутации, а доверительный
интервал — неопределённость из-за пропусков.

## Анализ отношения шансов

Объедините результаты на логарифмической шкале, затем выполните обратное
преобразование.

\
`log_or`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.18``, ``0.21``, ``0.15``, ``0.19``, ``0.23``)`\
`se_log_or`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.09``, ``0.10``, ``0.09``, ``0.08``, ``0.11``)`\
`res`` ``<-`` `[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(``log_or``, ``se_log_or``)`\
`res`

**Variance Information (5 Imputations)**

| Between |  Within |    Total |       DF |
|--------:|--------:|---------:|---------:|
| 0.00092 | 0.00894 | 0.010044 | 331.0818 |

**Missing Data Diagnostics**

| Relative Increase in Variance | Fraction Missing Information | Relative Efficiency |
|---:|---:|---:|
| 0.12349 | 0.115245 | 0.97747 |

**Parameter Estimates (5 Imputations)**

| Estimate | Std Error |       LCL |      UCL |       DF |
|---------:|----------:|----------:|---------:|---------:|
|    0.192 |   0.10022 | -0.005148 | 0.389148 | 331.0818 |

**Hypothesis Test**

| Minimum | Maximum | Theta0 | Statistic |   PValue |
|--------:|--------:|-------:|----------:|---------:|
|    0.15 |    0.23 |      0 |   1.91579 | 0.056253 |

\
[`exp`](https://rdrr.io/r/base/Log.html)`(`[`c`](https://rdrr.io/r/base/c.html)`(``OR ``=`` ``res``$``Estimate``, LCL ``=`` ``res``$``lcl``, UCL ``=`` ``res``$``ucl``)``)`\
`#>        OR       LCL       UCL `\
`#> 1.2116705 0.9948654 1.4757226`

## Анализ отношения рисков

Модели Кокса обычно возвращают логарифм отношения рисков.

\
`log_hr`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``-``0.22``, ``-``0.17``, ``-``0.31``, ``-``0.28``, ``-``0.24``)`\
`se`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.14``, ``0.13``, ``0.15``, ``0.12``, ``0.13``)`\
`res`` ``<-`` `[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(``log_hr``, ``se``)`\
`res`

**Variance Information (5 Imputations)**

| Between |  Within |    Total |       DF |
|--------:|--------:|---------:|---------:|
| 0.00293 | 0.01806 | 0.021576 | 150.6275 |

**Missing Data Diagnostics**

| Relative Increase in Variance | Fraction Missing Information | Relative Efficiency |
|---:|---:|---:|
| 0.194684 | 0.173856 | 0.966397 |

**Parameter Estimates (5 Imputations)**

| Estimate | Std Error |       LCL |      UCL |       DF |
|---------:|----------:|----------:|---------:|---------:|
|   -0.244 |  0.146888 | -0.534226 | 0.046226 | 150.6275 |

**Hypothesis Test**

| Minimum | Maximum | Theta0 | Statistic |   PValue |
|--------:|--------:|-------:|----------:|---------:|
|   -0.31 |   -0.17 |      0 | -1.661133 | 0.098767 |

\
[`exp`](https://rdrr.io/r/base/Log.html)`(`[`c`](https://rdrr.io/r/base/c.html)`(``HR ``=`` ``res``$``Estimate``, LCL ``=`` ``res``$``lcl``, UCL ``=`` ``res``$``ucl``)``)`\
`#>        HR       LCL       UCL `\
`#> 0.7834876 0.5861225 1.0473115`

## Степени свободы для малой выборки

Предположим, что анализ полных данных имел бы $`v_0 = 40`$ степеней
свободы:

\
`est`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.345``, ``0.303``, ``0.298``, ``0.378``)`\
`err`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.056``, ``0.101``, ``0.099``, ``0.034``)`\
\
`br`` ``<-`` `[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(``est``, ``err``, edf ``=`` ``40``)`\
`rubin`` ``<-`` `[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(``est``, ``err``)`\
\
[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(`\
`  method ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"Барнард — Рубин (edf=40)"``, ``"Асимптотическая формула Рубина"``)``,`\
`  df ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``br``$``df``, ``rubin``$``df``)``,`\
`  lcl ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``br``$``lcl``, ``rubin``$``lcl``)``,`\
`  ucl ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``br``$``ucl``, ``rubin``$``ucl``)`\
`)`\
`#>                           method       df       lcl       ucl`\
`#> 1       Барнард — Рубин (edf=40) 19.57893 0.1458573 0.5161427`\
`#> 2 Асимптотическая формула Рубина 58.27270 0.1535973 0.5084027`

Скорректированные степени свободы меньше, поэтому доверительные
интервалы немного шире.

## Сравнение с SAS PROC MIANALYZE

[`mianalyze()`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)
— одномерный аналог SAS `PROC MIANALYZE`. Формулы для $`\bar{Q}`$,
$`\bar{U}`$, $`B`$, $`T`$, $`r`$, $`\hat\lambda`$, $`RE`$, $`v_m`$ и
скорректированного $`v_m^*`$ соответствуют руководству SAS/STAT (глава
*The MIANALYZE Procedure*).

| SAS `PROC MIANALYZE` | [`mianalyze()`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md) |
|----|----|
| Оценки и стандартные ошибки (`STDERR` / `PARMS`) | `est`, `err` |
| `ALPHA=` | `alpha` (по умолчанию `0.05`) |
| `THETA0=` | `theta0` (по умолчанию `0`) |
| `EDF=` (Барнард — Рубин) | `edf` (по умолчанию `Inf`, без поправки) |
| — | `v0` (устаревший псевдоним `edf`) |

В SAS, если `EDF=` не указан, по умолчанию используется `EDF=1` без
поправки. В **kstools** отсутствие `edf` (или `edf = Inf`) означает
асимптотические степени свободы Рубина без поправки Барнарда — Рубина.

Поддерживаются объединённая оценка, полная дисперсия, t-доверительный
интервал и тест, диагностики `r`, `lambda`, `RE` и поправка степеней
свободы через `edf`. Многомерные тесты Вальда (`MULT` / `MULTIVARIATE`),
гипотезы `TEST` и объединение только по полной ковариационной матрице
без стандартных ошибок отдельных параметров не реализованы.

### Пример SAS 58.1: средние и стандартные ошибки, `EDF=30`

В примере 58.1 руководства SAS/STAT 12.3 объединены средние и
стандартные ошибки по $`m = 5`$ импутациям, `EDF=30` (объём выборки
$`n=31`$). Ниже воспроизводится результат для Oxygen по опубликованной
таблице:

\
`oxygen`` ``<-`` `[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(`\
`  est ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``47.0120``, ``47.2407``, ``47.4995``, ``47.1485``, ``47.0042``)``,`\
`  err ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.95984``, ``0.93540``, ``1.00766``, ``0.95439``, ``0.96528``)``,`\
`  edf ``=`` ``30`\
`)`\
`oxygen`

**Variance Information (5 Imputations)**

| Between |   Within |    Total |       DF |
|--------:|---------:|---------:|---------:|
| 0.04147 | 0.930854 | 0.980619 | 26.29868 |

**Missing Data Diagnostics**

| Relative Increase in Variance | Fraction Missing Information | Relative Efficiency |
|---:|---:|---:|
| 0.053461 | 0.051968 | 0.989713 |

**Parameter Estimates (5 Imputations)**

| Estimate | Std Error |      LCL |      UCL |       DF |
|---------:|----------:|---------:|---------:|---------:|
| 47.18098 |  0.990262 | 45.14659 | 49.21537 | 26.29868 |

**Hypothesis Test**

| Minimum | Maximum | Theta0 | Statistic | PValue |
|--------:|--------:|-------:|----------:|-------:|
| 47.0042 | 47.4995 |      0 |  47.64495 |      0 |

Сравнение с выводом SAS 58.1.2 / 58.1.3 для Oxygen. Небольшие
расхождения ожидаемы: входные средние и стандартные ошибки в руководстве
округлены.

\
`sas_oxygen`` ``<-`` `[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(`\
`  quantity ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"Estimate"``, ``"StdErr"``, ``"Between"``, ``"Within"``, ``"Total"``,`\
`               ``"DF"``, ``"r"``, ``"lambda"``, ``"RE"``, ``"LCL"``, ``"UCL"``)``,`\
`  sas ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``47.180993``, ``0.990266``, ``0.041478``, ``0.930853``, ``0.980626``,`\
`          ``26.298``, ``0.053471``, ``0.051977``, ``0.989712``, ``45.1466``, ``49.2154``)``,`\
`  mianalyze ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``oxygen``$``Estimate``, ``oxygen``$``StdErr``, ``oxygen``$``Vb``, ``oxygen``$``Vw``,`\
`                ``oxygen``$``Vt``, ``oxygen``$``df``, ``oxygen``$``r``, ``oxygen``$``lambda``, ``oxygen``$``re``,`\
`                ``oxygen``$``lcl``, ``oxygen``$``ucl``)`\
`)`\
`sas_oxygen``$``abs_diff`` ``<-`` `[`abs`](https://rdrr.io/r/base/MathFun.html)`(``sas_oxygen``$``mianalyze`` ``-`` ``sas_oxygen``$``sas``)`\
`knitr``::`[`kable`](https://rdrr.io/pkg/knitr/man/kable.html)`(``sas_oxygen``, digits ``=`` ``6``)`

| quantity |       sas | mianalyze | abs_diff |
|:---------|----------:|----------:|---------:|
| Estimate | 47.180993 | 47.180980 | 0.000013 |
| StdErr   |  0.990266 |  0.990262 | 0.000004 |
| Between  |  0.041478 |  0.041470 | 0.000008 |
| Within   |  0.930853 |  0.930854 | 0.000001 |
| Total    |  0.980626 |  0.980619 | 0.000007 |
| DF       | 26.298000 | 26.298679 | 0.000679 |
| r        |  0.053471 |  0.053461 | 0.000010 |
| lambda   |  0.051977 |  0.051968 | 0.000009 |
| RE       |  0.989712 |  0.989713 | 0.000001 |
| LCL      | 45.146600 | 45.146592 | 0.000008 |
| UCL      | 49.215400 | 49.215368 | 0.000032 |

Аналогично воспроизводятся результаты для RunTime и RunPulse из этого
примера, а также коэффициенты регрессии из примера 58.3 для разных
значений `EDF` (включая `EDF=28`). Автоматические проверки находятся в
`tests/testthat/test-ks_mianalyze-sas.R`.

### Относительная эффективность (таблица SAS 58.2)

В таблице SAS используется $`RE = 1/(1+\lambda/m)`$:

\
`re_grid`` ``<-`` `[`expand.grid`](https://rdrr.io/r/base/expand.grid.html)`(`\
`  m ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``3``, ``5``, ``10``, ``20``)``,`\
`  lambda ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``0.1``, ``0.2``, ``0.3``, ``0.5``, ``0.7``)`\
`)`\
`re_grid``$``RE`` ``<-`` `[`with`](https://rdrr.io/r/base/with.html)`(``re_grid``, ``1`` ``/`` ``(``1`` ``+`` ``lambda`` ``/`` ``m``)``)`\
`knitr``::`[`kable`](https://rdrr.io/pkg/knitr/man/kable.html)`(`[`xtabs`](https://rdrr.io/r/stats/xtabs.html)`(``RE`` ``~`` ``m`` ``+`` ``lambda``, data ``=`` ``re_grid``)``, digits ``=`` ``4``,`\
`             caption ``=`` ``"Относительная эффективность (таблица SAS 58.2)"``)`

|     |    0.1 |    0.2 |    0.3 |    0.5 |    0.7 |
|:----|-------:|-------:|-------:|-------:|-------:|
| 3   | 0.9677 | 0.9375 | 0.9091 | 0.8571 | 0.8108 |
| 5   | 0.9804 | 0.9615 | 0.9434 | 0.9091 | 0.8772 |
| 10  | 0.9901 | 0.9804 | 0.9709 | 0.9524 | 0.9346 |
| 20  | 0.9950 | 0.9901 | 0.9852 | 0.9756 | 0.9662 |

Относительная эффективность (таблица SAS 58.2) {.table .caption-top}

### Соответствие вызовов R и SAS

SAS:

``` sas
proc mianalyze data=outuni edf=30;
  modeleffects Oxygen;
  stderr SOxygen;
run;
```

Эквивалентный вызов в R:

\
[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(``est ``=`` ``oxygen_est``, err ``=`` ``oxygen_se``, edf ``=`` ``30``)`

## Типичный рабочий процесс клинического исследования

Пример с пакетом **mice**:

\
[`library`](https://rdrr.io/r/base/library.html)`(`[`mice`](https://github.com/amices/mice)`)`\
\
`imp`` ``<-`` `[`mice`](https://amices.org/mice/reference/mice.html)`(``adsl``, m ``=`` ``20``)`\
`fits`` ``<-`` `[`with`](https://rdrr.io/r/base/with.html)`(``imp``, `[`lm`](https://rdrr.io/r/stats/lm.html)`(``CHG`` ``~`` ``TRT01A`` ``+`` ``BASE``)``)`\
\
`est`` ``<-`` `[`sapply`](https://rdrr.io/r/base/lapply.html)`(``fits``$``analyses``, ``function``(``x``)`\
`  `[`coef`](https://rdrr.io/r/stats/coef.html)`(`[`summary`](https://rdrr.io/r/base/summary.html)`(``x``)``)``[``"TRT01AActive"``, ``"Estimate"``]``)`\
`err`` ``<-`` `[`sapply`](https://rdrr.io/r/base/lapply.html)`(``fits``$``analyses``, ``function``(``x``)`\
`  `[`coef`](https://rdrr.io/r/stats/coef.html)`(`[`summary`](https://rdrr.io/r/base/summary.html)`(``x``)``)``[``"TRT01AActive"``, ``"Std. Error"``]``)`\
\
[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(``est``, ``err``)`

## Интерпретация результатов

| Показатель         | Значение                                     |
|--------------------|----------------------------------------------|
| `Vw` ($`\bar{U}`$) | Дисперсия внутри импутаций                   |
| `Vb` ($`B`$)       | Дисперсия между импутациями                  |
| `Vt` ($`T`$)       | Полная дисперсия                             |
| `r`                | Относительное увеличение дисперсии           |
| `lambda`           | Доля неопределённости из-за пропусков        |
| `RE`               | Относительная эффективность                  |
| `Estimate`         | Объединённая оценка $`\bar{Q}`$              |
| `StdErr`           | Объединённая стандартная ошибка $`\sqrt{T}`$ |
| `lcl` / `ucl`      | Границы доверительного интервала             |
| `t`, `pval`        | Статистика теста и двустороннее p-значение   |

Большое `Vb` относительно `Vw` указывает на существенную
неопределённость, связанную с пропущенными данными.

## Особые случаи

### Одна импутация

\
[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(``est ``=`` ``10``, err ``=`` ``2``)`

**Variance Information (1 Imputations)**

| Between | Within | Total |  DF |
|--------:|-------:|------:|----:|
|       0 |      4 |     4 | Inf |

**Missing Data Diagnostics**

| Relative Increase in Variance | Fraction Missing Information | Relative Efficiency |
|---:|---:|---:|
| 0 | 0 | 1 |

**Parameter Estimates (1 Imputations)**

| Estimate | Std Error |      LCL |      UCL |  DF |
|---------:|----------:|---------:|---------:|----:|
|       10 |         2 | 6.080072 | 13.91993 | Inf |

**Hypothesis Test**

| Minimum | Maximum | Theta0 | Statistic | PValue |
|--------:|--------:|-------:|----------:|-------:|
|      10 |      10 |      0 |         5 |  1e-06 |

В этом случае $`B=0`$, $`T=\bar{U}`$ и результат соответствует обычному
анализу полных данных.

### Отсутствие вариабельности между импутациями

\
[`mianalyze`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)`(``est ``=`` `[`rep`](https://rdrr.io/r/base/rep.html)`(``5``, ``5``)``, err ``=`` `[`rep`](https://rdrr.io/r/base/rep.html)`(``1``, ``5``)``)`

**Variance Information (5 Imputations)**

| Between | Within | Total |  DF |
|--------:|-------:|------:|----:|
|       0 |      1 |     1 | Inf |

**Missing Data Diagnostics**

| Relative Increase in Variance | Fraction Missing Information | Relative Efficiency |
|---:|---:|---:|
| 0 | 0 | 1 |

**Parameter Estimates (5 Imputations)**

| Estimate | Std Error |      LCL |      UCL |  DF |
|---------:|----------:|---------:|---------:|----:|
|        5 |         1 | 3.040036 | 6.959964 | Inf |

**Hypothesis Test**

| Minimum | Maximum | Theta0 | Statistic | PValue |
|--------:|--------:|-------:|----------:|-------:|
|       5 |       5 |      0 |         5 |  1e-06 |

Если все импутации дали одинаковую оценку, $`B=0`$ и дополнительная
неопределённость из-за пропусков не добавляется.

## Итоги

- [`mianalyze()`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)
  и
  [`ks_mianalyze()`](https://crow16384.github.io/kstools/reference/ks_mianalyze.md)
  объединяют оценки и стандартные ошибки по правилам Рубина:
  $`\bar{Q}`$, $`T=\bar{U}+(1+1/m)B`$, t-интервалы и тесты.
- Диагностики $`r`$, $`\hat\lambda`$ и $`RE`$ характеризуют влияние
  пропусков и эффективность при конечном числе импутаций.
- Аргумент `edf` включает поправку на степени свободы Барнарда —
  Рубина (1999) и соответствует `EDF=` в SAS.
- Совпадение с одномерным `PROC MIANALYZE` проверено по формулам
  SAS/STAT 12.3, таблице 58.2 и примерам 58.1 (`EDF=30`) и 58.3
  (`EDF=28`).
- Объединяйте оценки на шкале анализа (например, log-OR или log-HR),
  затем при необходимости преобразуйте доверительные интервалы.
- Используйте `edf`, если число остаточных степеней свободы невелико:
  тогда $`v_m`$ не превысит объём информации исходной выборки.

## Литература

Barnard, J. и Rubin, D.B. (1999). Small-sample degrees of freedom with
multiple imputation. *Biometrika*, 86, 948–955.

Rubin, D.B. (1987). *Multiple Imputation for Nonresponse in Surveys*.
Wiley.

SAS Institute Inc. (2013). *SAS/STAT 12.3 User’s Guide*. Глава 58, The
MIANALYZE Procedure. Cary, NC: SAS Institute Inc.

Van Buuren, S. (2018). *Flexible Imputation of Missing Data*. 2-е
издание. Chapman & Hall/CRC.
