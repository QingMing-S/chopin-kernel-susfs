# susfs 部署（本机已验证）

设备上的模块镜像模式失效，`/data/adb/ksu/modules.img` 在 post-fs-data 挂载后即被
drop，`/data/adb/modules` 每次开机都是空的，模块里的 service.sh 永远不执行。
所以规则改为走 `/data/adb/service.d/`，KernelSU 会可靠地执行它。

## 部署

```sh
adb push ksu_susfs /data/local/tmp/
adb push susfs_autoconfig.sh /data/local/tmp/
adb shell su -c 'mkdir -p /data/adb/susfs
  cp /data/local/tmp/ksu_susfs /data/adb/susfs/
  cp /data/local/tmp/susfs_autoconfig.sh /data/adb/service.d/
  chmod 755 /data/adb/susfs/ksu_susfs /data/adb/service.d/susfs_autoconfig.sh'
adb reboot
```

## 自检

```sh
adb push check.sh /data/local/tmp/ && adb shell chmod 755 /data/local/tmp/check.sh
adb shell sh /data/local/tmp/check.sh
```

期望输出 `7 hidden, 0 leaking`。

## 已知行为

`/system/bin/su` 上 `add_sus_path` 返回 1（日志 `Failed opening file`），因为
KernelSU 把 su 的 stat 结果伪装成 sh。但目录列表和 open() 两种检测途径实际都已
隐藏，`check.sh` 里两项都是 HIDDEN，属正常现象，无需处理。
