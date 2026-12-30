import Foundation

enum PrivacyContent {
    static let chinese = """
# 拼豆匠 隐私政策
最后更新：2026 年 7 月
拼豆匠是一款完全在你的设备上运行的离线应用。原则很简单：不收集、不上传、不追踪任何数据。
## 我们收集哪些数据
没有。拼豆匠不含账号系统、统计分析、广告或崩溃上报，也不会向任何服务器发送信息。
## 你的图片
你选择的图片仅在本机内存与本机存储中处理，用于生成拼豆图纸。图片与生成结果不会离开你的设备。
## 收藏与设置
你收藏的方案，以及主题、语言等偏好，都只保存在本设备的应用沙盒目录中。卸载应用即一并删除，我们无从访问。
## 相册权限
当你点击「保存到相册」时，应用会请求系统相册写入权限，仅用于把你主动导出的图片写入相册；除此之外不会读取你的相册。
## 网络
拼豆匠不发起任何网络请求，飞行模式下可完整使用全部功能。
## 联系方式
如有疑问，可通过 heapcn@gmail.com 联系开发者。
"""

    static let english = """
# Beadsmith Privacy Policy
Last updated: July 2026
Beadsmith is an offline app that runs entirely on your device. The principle is simple: we collect nothing, upload nothing, and track nothing.
## What we collect
Nothing. Beadsmith has no accounts, no analytics, no ads, and no crash reporting. It never sends information to any server.
## Your images
Images you pick are processed only in this device's memory and storage to generate bead patterns. Your images and the generated results never leave your device.
## Favorites and settings
Saved patterns and your theme and language preferences are stored only in this app's sandbox directory on this device. Uninstalling the app deletes them, and we have no way to access them.
## Photo library permission
When you tap "Save to album," the app requests system permission to write to your photo library, solely to save the image you explicitly export. It does not otherwise read your library.
## Network
Beadsmith makes no network requests. Every feature works fully in airplane mode.
## Contact
Questions? Reach the developer at heapcn@gmail.com.
"""

    static func body(usesChinese: Bool) -> String {
        if usesChinese {
            return chinese
        }
        return english
    }

    /// Privacy when language is follow system: Chinese locale → 中文正文，否则英文；缺失英文时已由 `usesChinese` 回退。
    static func body(prefs: AppPreferences) -> String {
        body(usesChinese: prefs.usesChineseUI)
    }
}