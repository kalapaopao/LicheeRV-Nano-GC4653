# 独立 360p 网页预览（GC4653 / SG2002）

保持 1280×720 采集，由 VPSS 缩至 640×360 后硬件编码为 MJPEG。不需要识别模块，不改传感器配置、自启或时钟寄存器。MJPEG 有损。

在 Linux/WSL 使用项目匹配的 Sipeed SDK、交叉工具链及板端库。若不在仓库的 speed-fry/workspace 布局中，设置 SPEEDFRY_ROOT 为含 workspace 的 speed-fry 目录，再执行 bash modules/preview360/build-preview.sh。产物为 modules/preview360/build/camera-preview80。

将产物与 run-preview.sh 放到板端 /code/camera-preview80/360p/，赋予二进制执行权限；确认摄像头空闲后，在板端前台运行 sh /code/camera-preview80/360p/run-preview.sh。脚本绑定 10.168.97.1:8081；不同 USB IP 需调整脚本。仅支持一个观看客户端，最长 600 秒或超温停止；Ctrl+C 正常退出。日志位于同目录 run.*。需切回旧版时先正常退出，再启动原版。

板端短测：35 秒内采集约 80.00 FPS，零重复 PTS、取帧超时和编码错误。客户端 5 秒收 311 帧，约 62.2 FPS，16.8 Mbit/s；并非浏览器显示帧率，未做同条件长测。
