# 仓颉包兼容性检查

本章介绍**仓颉包兼容性检查**机制。仓颉运行时在加载仓颉包的过程中会执行二进制版本兼容性检查，帮助开发者及早识别运行时与已编译包之间的版本不匹配问题（该检查无法拦截所有二进制兼容性问题）。

## 检查规则

假设仓颉运行时的版本号为 `a.b.c`，待加载的仓颉包的版本号为 `x.y.z`。满足如下任一情况即为兼容：

- 当 `a` 和 `x` 均为 0 时，`a == x && b == y && c == z`。
- 当 `a` 和 `x` 均不为 0 时，`a == x`。

如果两个版本兼容，则继续执行后续包加载过程。如果不满足兼容性要求，则会出现以下两种报错场景：

- 场景一：被加载的是仓颉 core 包，则仓颉运行时终止执行，报错信息中包含仓颉运行时版本号和 core 包版本号。

    ```shell
    F executable cangjie file libcangjie-std-core.so version 0.1.0 is not compatible with deployed cangjie runtime version 0.2.0
    ```

- 场景二：被加载的包为仓颉 core 包以外的其他包，仓颉运行时报错并抛出 IncompatiblePackageException 异常，异常信息中包含仓颉运行时版本号和被加载包的版本号。

    ```shell
    E executable cangjie file liba.so version 0.2.0 is not compatible with deployed cangjie runtime version 0.1.0
    An exception has occurred:
    IncompatiblePackageException: executable cangjie file liba.so version 0.2.0 is not compatible with deployed cangjie runtime version 0.1.0
        at package_global_init(:0)
        at package_global_init(:0)
    ```
