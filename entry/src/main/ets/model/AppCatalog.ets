import { bundleManager } from '@kit.AbilityKit';

export type AppGroupCategory = 'browser' | 'social' | 'media' | 'office' | 'life';
export type AppCategory = 'installed' | 'selected' | 'custom' | 'store' | AppGroupCategory | 'all';

export interface AppCatalogItem {
  name: string;
  enName: string;
  bundleName: string;
  category: AppGroupCategory;
  color: string;
  icon: Resource;
  brandIcon?: Resource;
  probeLinks: string[];
  isSystemBuiltIn?: boolean;
  isAndroidContainer?: boolean;
  probed?: boolean;
  installed?: boolean;
}

export interface InferredAppVisual {
  icon: Resource;
  color: string;
}

const FALLBACK_COLORS: string[] = [
  '#2563EB', '#0EA5E9', '#10B981', '#F59E0B', '#EA580C',
  '#E11D48', '#8B5CF6', '#4F46E5', '#0D9488', '#334155'
];

function pickHashColor(bundleName: string): string {
  let hash = 0;
  for (let i = 0; i < bundleName.length; i++) {
    hash = (hash * 31 + bundleName.charCodeAt(i)) & 0x7fffffff;
  }
  return FALLBACK_COLORS[hash % FALLBACK_COLORS.length];
}

function hasAnyKeyword(lower: string, keywords: string[]): boolean {
  for (let i = 0; i < keywords.length; i++) {
    if (lower.indexOf(keywords[i]) >= 0) {
      return true;
    }
  }
  return false;
}

export function inferAppVisual(bundleName: string, category?: AppGroupCategory): InferredAppVisual {
  const lower = bundleName.trim().toLowerCase();
  const hashColor = pickHashColor(lower);

  if (hasAnyKeyword(lower, ['droi', 'abroad', 'container', 'gbox', 'sandbox'])) {
    return { icon: $r('app.media.ic_app_container'), color: '#2563EB' };
  }
  if (hasAnyKeyword(lower, ['browser', 'chrome', 'edge', 'quark', 'firefox', 'opera', 'safari', 'ucweb'])) {
    return { icon: $r('app.media.ic_app_browser'), color: '#0284C7' };
  }
  if (hasAnyKeyword(lower, ['thunder', 'xunlei', 'download', 'aria', 'idm', 'torrent'])) {
    return { icon: $r('app.media.ic_app_download'), color: '#1D4ED8' };
  }
  if (hasAnyKeyword(lower, ['wechat', 'mqq', 'qq', 'chat', 'mail', 'weibo', 'zhihu', 'dingtalk', 'feishu', 'lark', 'wework', 'meeting', 'tieba', 'douban', 'xhs', 'telegram', 'discord', 'twitter'])) {
    return { icon: $r('app.media.ic_app_chat'), color: '#0EA5E9' };
  }
  if (hasAnyKeyword(lower, ['music', 'audio', 'kugou', 'ximalaya', 'spotify', 'netease.cloud', 'qqmusic'])) {
    return { icon: $r('app.media.ic_app_music'), color: '#DC2626' };
  }
  if (hasAnyKeyword(lower, ['video', 'bili', 'tv', 'movie', 'douyin', 'aweme', 'kuaishou', 'qiyi', 'youku', 'youtube', 'netflix', 'player'])) {
    return { icon: $r('app.media.ic_app_video'), color: '#EC4899' };
  }
  if (hasAnyKeyword(lower, ['cloud', 'disk', 'drive', 'netdisk', 'databox', 'pan'])) {
    return { icon: $r('app.media.ic_app_cloud'), color: '#2563EB' };
  }
  if (hasAnyKeyword(lower, ['study', 'dict', 'youdao', 'shanbay', 'xuexitong', 'schedule', 'edu', 'learn', 'anki'])) {
    return { icon: $r('app.media.ic_app_study'), color: '#10B981' };
  }
  if (hasAnyKeyword(lower, ['doc', 'note', 'office', 'wps', 'pdf', 'md', 'read', 'book', 'scan', 'create', 'paint'])) {
    return { icon: $r('app.media.ic_app_doc'), color: '#EA580C' };
  }
  if (hasAnyKeyword(lower, ['map', 'nav', 'didi', 'trip', 'ctrip', 'rail', '12306', 'ticket'])) {
    return { icon: $r('app.media.ic_app_map'), color: '#2563EB' };
  }
  if (hasAnyKeyword(lower, ['pay', 'bank', 'cmb', 'icbc', 'ccb', 'mall', 'shop', 'taobao', 'jd.', 'pinduoduo', 'meituan', 'ele', 'idlefish', 'dianping', 'market', 'appgallery', 'vmall', 'cainiao'])) {
    return { icon: $r('app.media.ic_app_shop'), color: '#E11D48' };
  }
  if (hasAnyKeyword(lower, ['huawei.hmos', 'ohos.', 'system', 'settings', 'monitor', 'file', 'photo', 'gallery', 'weather', 'calendar', 'health'])) {
    return { icon: $r('app.media.ic_app_system'), color: '#0D9488' };
  }

  if (category === 'browser') { return { icon: $r('app.media.ic_app_browser'), color: '#0284C7' }; }
  if (category === 'social') { return { icon: $r('app.media.ic_app_chat'), color: '#0EA5E9' }; }
  if (category === 'media') { return { icon: $r('app.media.ic_app_video'), color: '#EC4899' }; }
  if (category === 'office') { return { icon: $r('app.media.ic_app_doc'), color: '#6366F1' }; }
  if (category === 'life') { return { icon: $r('app.media.ic_app_shop'), color: '#10B981' }; }

  return { icon: $r('app.media.ic_app_custom'), color: hashColor };
}

const RAW_APP_CATALOG: AppCatalogItem[] = [
  // 浏览器与安卓/海外容器
  { name: '卓易通 (含内部所有安卓软件)', enName: 'DroiTong (All Android Apps)', bundleName: 'com.droi.tong', category: 'browser', color: '#2563EB', icon: $r('app.media.ic_app_container'), brandIcon: $r('app.media.app_icon_droitong'), probeLinks: ['droitong://setting_clean_boost', 'droitong://'], isAndroidContainer: true },
  { name: '出境易 (含内部海外软件)', enName: 'Abroad Easy (Container)', bundleName: 'com.easy.hmos.abroad', category: 'browser', color: '#0EA5E9', icon: $r('app.media.ic_app_container'), brandIcon: $r('app.media.app_icon_abroad'), probeLinks: ['abroad://com.easy.hmos.abroad/open', 'abroad://easy.hmos.abroad/open', 'abroad://'], isAndroidContainer: true },
  { name: '华为浏览器', enName: 'Huawei Browser', bundleName: 'com.huawei.hmos.browser', category: 'browser', color: '#0284C7', icon: $r('app.media.ic_app_browser'), brandIcon: $r('app.media.app_icon_huawei_browser'), probeLinks: ['hwbrowser://'], isSystemBuiltIn: true },
  { name: '夸克浏览器', enName: 'Quark Browser', bundleName: 'com.quark.ohosbrowser', category: 'browser', color: '#4F46E5', icon: $r('app.media.ic_app_browser'), brandIcon: $r('app.media.app_icon_quark'), probeLinks: ['qklink://'] },
  { name: 'UC浏览器', enName: 'UC Browser', bundleName: 'com.uc.browser.hmos', category: 'browser', color: '#F97316', icon: $r('app.media.ic_app_browser'), brandIcon: $r('app.media.app_icon_uc'), probeLinks: ['ucbrowser://'] },
  { name: '百度', enName: 'Baidu App', bundleName: 'com.baidu.baiduapp', category: 'browser', color: '#2563EB', icon: $r('app.media.ic_app_browser'), brandIcon: $r('app.media.app_icon_baidu'), probeLinks: ['baiduboxapp://'] },
  { name: '迅雷', enName: 'Thunder', bundleName: 'com.xunlei.thunder', category: 'browser', color: '#1D4ED8', icon: $r('app.media.ic_app_download'), brandIcon: $r('app.media.app_icon_thunder'), probeLinks: ['thunder://'] },

  // 社交与通讯
  { name: '微信', enName: 'WeChat', bundleName: 'com.tencent.wechat', category: 'social', color: '#07C160', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_wechat'), probeLinks: ['weixin://'] },
  { name: 'QQ', enName: 'QQ', bundleName: 'com.tencent.mqq', category: 'social', color: '#12B7F5', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_qq'), probeLinks: ['mqqapi://'] },
  { name: '小红书', enName: 'Xiaohongshu', bundleName: 'com.xingin.xhs_hos', category: 'social', color: '#EF4444', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_xiaohongshu'), probeLinks: ['xhsdiscover://'] },
  { name: '微博', enName: 'Weibo', bundleName: 'com.sina.weibo.stage', category: 'social', color: '#F97316', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_weibo'), probeLinks: ['sinaweibo://'] },
  { name: '知乎', enName: 'Zhihu', bundleName: 'com.zhihu.hmos', category: 'social', color: '#0066FF', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_zhihu'), probeLinks: ['zhihu://'] },
  { name: '钉钉', enName: 'DingTalk', bundleName: 'com.dingtalk.hmos', category: 'social', color: '#0284C7', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_dingtalk'), probeLinks: ['dingtalk://'] },
  { name: '飞书', enName: 'Feishu / Lark', bundleName: 'com.ss.feishu.hmos', category: 'social', color: '#0EA5E9', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_feishu'), probeLinks: ['feishu://'] },
  { name: '企业微信', enName: 'WeCom', bundleName: 'com.tencent.wework.hmos', category: 'social', color: '#2563EB', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_wecom'), probeLinks: ['wxwork://'] },
  { name: '腾讯会议', enName: 'Tencent Meeting', bundleName: 'com.tencent.meeting.app', category: 'social', color: '#2563EB', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_tencent_meeting'), probeLinks: [] },
  { name: '百度贴吧', enName: 'Baidu Tieba', bundleName: 'com.baidu.tieba.hmos', category: 'social', color: '#3B82F6', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_tieba'), probeLinks: ['tieba://'] },
  { name: '豆瓣', enName: 'Douban', bundleName: 'com.douban.frodo.hm', category: 'social', color: '#16A34A', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_douban'), probeLinks: ['douban://'] },
  { name: '虎扑', enName: 'Hupu', bundleName: 'com.hupu.games.hmos', category: 'social', color: '#DC2626', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_hupu'), probeLinks: [] },
  { name: '畅连', enName: 'MeeTime', bundleName: 'com.huawei.hmos.meetimeservice', category: 'social', color: '#0284C7', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_meetime'), probeLinks: [], isSystemBuiltIn: true },
  { name: '华为邮箱', enName: 'Huawei Email', bundleName: 'com.huawei.hmos.email', category: 'social', color: '#0284C7', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_huawei_email'), probeLinks: [] },
  { name: '网易邮箱大师', enName: 'NetEase Mail', bundleName: 'com.netease.mail.hmos', category: 'social', color: '#DC2626', icon: $r('app.media.ic_app_chat'), brandIcon: $r('app.media.app_icon_netease_mail'), probeLinks: [] },

  // 影音与阅读
  { name: '哔哩哔哩', enName: 'Bilibili', bundleName: 'yylx.danmaku.bili', category: 'media', color: '#EC4899', icon: $r('app.media.ic_app_video'), brandIcon: $r('app.media.app_icon_bilibili'), probeLinks: ['bilibili://root', 'bilibili://home', 'bilibili://'] },
  { name: '抖音', enName: 'Douyin', bundleName: 'com.ss.hm.ugc.aweme', category: 'media', color: '#1E293B', icon: $r('app.media.ic_app_video'), brandIcon: $r('app.media.app_icon_douyin'), probeLinks: ['snssdk1128://'] },
  { name: '快手', enName: 'Kuaishou', bundleName: 'com.kuaishou.hmapp', category: 'media', color: '#F97316', icon: $r('app.media.ic_app_video'), brandIcon: $r('app.media.app_icon_kuaishou'), probeLinks: ['kwai://'] },
  { name: '爱奇艺', enName: 'iQIYI', bundleName: 'com.qiyi.video.hmos', category: 'media', color: '#16A34A', icon: $r('app.media.ic_app_video'), brandIcon: $r('app.media.app_icon_iqiyi'), probeLinks: ['qiyi://'] },
  { name: '腾讯视频', enName: 'Tencent Video', bundleName: 'com.tencent.videohm', category: 'media', color: '#EA580C', icon: $r('app.media.ic_app_video'), brandIcon: $r('app.media.app_icon_tencent_video'), probeLinks: ['tenvideo://'] },
  { name: '优酷视频', enName: 'Youku', bundleName: 'com.youku.next', category: 'media', color: '#0EA5E9', icon: $r('app.media.ic_app_video'), brandIcon: $r('app.media.app_icon_youku'), probeLinks: ['youku://'] },
  { name: '芒果TV', enName: 'Mango TV', bundleName: 'com.mgtv.phone.hmos', category: 'media', color: '#EA580C', icon: $r('app.media.ic_app_video'), brandIcon: $r('app.media.app_icon_mgtv'), probeLinks: [] },
  { name: '网易云音乐', enName: 'NetEase Music', bundleName: 'com.netease.cloudmusic.hm', category: 'media', color: '#DC2626', icon: $r('app.media.ic_app_music'), brandIcon: $r('app.media.app_icon_netease_music'), probeLinks: ['orpheus://'] },
  { name: 'QQ音乐', enName: 'QQ Music', bundleName: 'com.tencent.hm.qqmusic', category: 'media', color: '#10B981', icon: $r('app.media.ic_app_music'), brandIcon: $r('app.media.app_icon_qqmusic'), probeLinks: ['qqmusic://'] },
  { name: '酷狗音乐概念版', enName: 'Kugou Lite', bundleName: 'com.kugou.hmmusic.lite', category: 'media', color: '#2563EB', icon: $r('app.media.ic_app_music'), brandIcon: $r('app.media.app_icon_kugou_lite'), probeLinks: ['kugouyouth://m.kugou.com', 'kugouyouth://'] },
  { name: '酷狗音乐', enName: 'Kugou Music', bundleName: 'com.kugou.hmmusic', category: 'media', color: '#0284C7', icon: $r('app.media.ic_app_music'), brandIcon: $r('app.media.app_icon_kugou'), probeLinks: ['kugou://'] },
  { name: '喜马拉雅', enName: 'Ximalaya', bundleName: 'com.ximalaya.ting.hm', category: 'media', color: '#EA580C', icon: $r('app.media.ic_app_music'), brandIcon: $r('app.media.app_icon_ximalaya'), probeLinks: ['ximalaya://'] },
  { name: '番茄免费小说', enName: 'Fanqie Novel', bundleName: 'com.dragon.read.next', category: 'media', color: '#F97316', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_fanqie'), probeLinks: [] },
  { name: '微信读书', enName: 'WeRead', bundleName: 'com.tencent.weread.hmos', category: 'media', color: '#2563EB', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_weread'), probeLinks: [] },
  { name: '华为视频', enName: 'Huawei Video', bundleName: 'com.huawei.hmos.videoplayer', category: 'media', color: '#7C3AED', icon: $r('app.media.ic_app_video'), brandIcon: $r('app.media.app_icon_huawei_video'), probeLinks: [], isSystemBuiltIn: true },
  { name: '华为音乐', enName: 'Huawei Music', bundleName: 'com.huawei.hms.musicservice', category: 'media', color: '#DC2626', icon: $r('app.media.ic_app_music'), brandIcon: $r('app.media.app_icon_huawei_music'), probeLinks: [], isSystemBuiltIn: true },

  // 办公、AI 与学习
  { name: 'WPS Office', enName: 'WPS Office', bundleName: 'cn.wps.office.hap', category: 'office', color: '#EA580C', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_wps'), probeLinks: ['ksowps://'] },
  { name: '百度网盘', enName: 'Baidu Netdisk', bundleName: 'com.baidu.netdisk.hmos', category: 'office', color: '#2563EB', icon: $r('app.media.ic_app_cloud'), brandIcon: $r('app.media.app_icon_baidupan'), probeLinks: ['bdnetdisk://n', 'bdnetdisk://'] },
  { name: '阿里云盘', enName: 'Aliyun Drive', bundleName: 'com.alicloud.databox.hmos', category: 'office', color: '#6366F1', icon: $r('app.media.ic_app_cloud'), brandIcon: $r('app.media.app_icon_alipan'), probeLinks: ['alipan://'] },
  { name: '有道词典', enName: 'Youdao Dict', bundleName: 'com.hm.youdao', category: 'office', color: '#E11D48', icon: $r('app.media.ic_app_study'), brandIcon: $r('app.media.app_icon_youdao'), probeLinks: ['yddict://youdao.com', 'yddict://'] },
  { name: '学习通', enName: 'Chaoxing', bundleName: 'com.xuexitong.study', category: 'office', color: '#EF4444', icon: $r('app.media.ic_app_study'), brandIcon: $r('app.media.app_icon_chaoxing'), probeLinks: ['cxstudy://'] },
  { name: '一笔记 Notein', enName: 'Notein', bundleName: 'com.orion.notein.hm', category: 'office', color: '#6366F1', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_notein'), probeLinks: [] },
  { name: '扇贝单词', enName: 'Shanbay', bundleName: 'com.shanbay.hmsentence', category: 'office', color: '#10B981', icon: $r('app.media.ic_app_study'), brandIcon: $r('app.media.app_icon_shanbay'), probeLinks: ['shanbay-jpush-words://notification/open', 'shanbay-jpush-words://'] },
  { name: '讯飞听见', enName: 'iFlyRec', bundleName: 'com.iflyrec.hmtjapp', category: 'office', color: '#0EA5E9', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_iflyrec'), probeLinks: ['hmtjapp://com.iflyrec.hmtjapp', 'hmtjapp://'] },
  { name: 'WakeUp课程表', enName: 'WakeUp Schedule', bundleName: 'fun.wakeup.schedule', category: 'office', color: '#F59E0B', icon: $r('app.media.ic_app_study'), brandIcon: $r('app.media.app_icon_wakeup'), probeLinks: [] },
  { name: 'DeepSeek', enName: 'DeepSeek', bundleName: 'com.hmds.deepseek', category: 'office', color: '#2563EB', icon: $r('app.media.ic_app_custom'), brandIcon: $r('app.media.app_icon_deepseek'), probeLinks: [] },
  { name: '豆包', enName: 'Doubao', bundleName: 'com.ss.hm.nova', category: 'office', color: '#0EA5E9', icon: $r('app.media.ic_app_custom'), brandIcon: $r('app.media.app_icon_doubao'), probeLinks: [] },
  { name: 'EasyMD', enName: 'EasyMD', bundleName: 'com.easymd.reader', category: 'office', color: '#0F766E', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_easymd'), probeLinks: [] },
  { name: '扫描全能王', enName: 'CamScanner', bundleName: 'com.intsig.camscanner.hmos', category: 'office', color: '#0EA5E9', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_camscanner'), probeLinks: [] },
  { name: '华为笔记', enName: 'Huawei Notes', bundleName: 'com.huawei.hmos.hinote', category: 'office', color: '#D97706', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_huawei_notes'), probeLinks: [], isSystemBuiltIn: true },
  { name: '备忘录', enName: 'Notepad', bundleName: 'com.huawei.hmos.notepad', category: 'office', color: '#F59E0B', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_huawei_notepad'), probeLinks: [], isSystemBuiltIn: true },
  { name: '天生会画', enName: 'GoPaint', bundleName: 'com.huawei.hmos.hicreate', category: 'office', color: '#8B5CF6', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_gopaint'), probeLinks: [], isSystemBuiltIn: true },
  { name: '华为云空间', enName: 'Huawei Cloud', bundleName: 'com.huawei.hmos.clouddrive', category: 'office', color: '#0EA5E9', icon: $r('app.media.ic_app_cloud'), brandIcon: $r('app.media.app_icon_huawei_cloud'), probeLinks: ['hidisk://'], isSystemBuiltIn: true },
  { name: '文件管理', enName: 'Files', bundleName: 'com.huawei.hmos.filemanager', category: 'office', color: '#0D9488', icon: $r('app.media.ic_app_system'), brandIcon: $r('app.media.app_icon_huawei_files'), probeLinks: [], isSystemBuiltIn: true },
  { name: '华为预览', enName: 'Huawei Preview', bundleName: 'com.huawei.hmos.hipreview', category: 'office', color: '#475569', icon: $r('app.media.ic_app_doc'), brandIcon: $r('app.media.app_icon_huawei_preview'), probeLinks: [], isSystemBuiltIn: true },
  { name: 'SysMonitor 监控', enName: 'SysMonitor', bundleName: 'com.yemi.sysMonitor', category: 'office', color: '#334155', icon: $r('app.media.ic_app_system'), brandIcon: $r('app.media.app_icon_sysmonitor'), probeLinks: [] },

  // 生活、购物、出行、金融与系统
  { name: '支付宝', enName: 'Alipay', bundleName: 'com.alipay.mobile.client', category: 'life', color: '#0284C7', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_alipay'), probeLinks: ['alipays://'] },
  { name: '淘宝', enName: 'Taobao', bundleName: 'com.taobao.taobao4hmos', category: 'life', color: '#EA580C', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_taobao'), probeLinks: ['taobao://'] },
  { name: '京东', enName: 'JD.com', bundleName: 'com.jd.hm.mall', category: 'life', color: '#DC2626', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_jd'), probeLinks: ['openapp.jdmobile://'] },
  { name: '拼多多', enName: 'Pinduoduo', bundleName: 'com.xunmeng.pinduoduo.hmos', category: 'life', color: '#E11D48', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_pinduoduo'), probeLinks: ['pinduoduo://'] },
  { name: '闲鱼', enName: 'Idlefish', bundleName: 'com.taobao.idlefish4ohos', category: 'life', color: '#F59E0B', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_xianyu'), probeLinks: ['fleamarket://'] },
  { name: '美团', enName: 'Meituan', bundleName: 'com.sankuai.hmeituan', category: 'life', color: '#EAB308', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_meituan'), probeLinks: ['imeituan://'] },
  { name: '饿了么', enName: 'Ele.me', bundleName: 'me.ele.hmos', category: 'life', color: '#0EA5E9', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_eleme'), probeLinks: ['eleme://'] },
  { name: '大众点评', enName: 'Dianping', bundleName: 'com.dianping.hmos', category: 'life', color: '#F97316', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_dianping'), probeLinks: ['dianping://'] },
  { name: '得物', enName: 'Poizon / Dewu', bundleName: 'com.shizhuang.duapp.hmos', category: 'life', color: '#0F172A', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_dewu'), probeLinks: [] },
  { name: '高德地图', enName: 'Amap', bundleName: 'com.amap.hmapp', category: 'life', color: '#2563EB', icon: $r('app.media.ic_app_map'), brandIcon: $r('app.media.app_icon_amap'), probeLinks: ['amapuri://'] },
  { name: '百度地图', enName: 'Baidu Map', bundleName: 'com.baidu.hmmap', category: 'life', color: '#1D4ED8', icon: $r('app.media.ic_app_map'), brandIcon: $r('app.media.app_icon_baidumap'), probeLinks: ['baidumap://'] },
  { name: '携程旅行', enName: 'Trip.com / Ctrip', bundleName: 'com.ctrip.harmonynext', category: 'life', color: '#2563EB', icon: $r('app.media.ic_app_map'), brandIcon: $r('app.media.app_icon_ctrip'), probeLinks: ['ctrip://'] },
  { name: '铁路 12306', enName: 'Railway 12306', bundleName: 'com.MobileTicket.hmos', category: 'life', color: '#0284C7', icon: $r('app.media.ic_app_map'), brandIcon: $r('app.media.app_icon_railway12306'), probeLinks: [] },
  { name: '滴滴出行', enName: 'DiDi', bundleName: 'com.sdu.didi.psnger.hm', category: 'life', color: '#EA580C', icon: $r('app.media.ic_app_map'), brandIcon: $r('app.media.app_icon_didi'), probeLinks: [] },
  { name: '招商银行', enName: 'CMB Bank', bundleName: 'com.cmbchina.harmony', category: 'life', color: '#DC2626', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_cmb'), probeLinks: [] },
  { name: '中国工商银行', enName: 'ICBC Bank', bundleName: 'com.icbc.harmonyclient', category: 'life', color: '#B91C1C', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_icbc'), probeLinks: [] },
  { name: '中国建设银行', enName: 'CCB Bank', bundleName: 'com.chinamworld.main.hmos', category: 'life', color: '#1D4ED8', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_ccb'), probeLinks: [] },
  { name: '云闪付', enName: 'UnionPay', bundleName: 'com.unionpay.hmos', category: 'life', color: '#E11D48', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_unionpay'), probeLinks: ['cloudpay://'] },
  { name: '顺丰速运', enName: 'SF Express', bundleName: 'com.sf.activity.hmos', category: 'life', color: '#1E293B', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_sfexpress'), probeLinks: [] },
  { name: '菜鸟', enName: 'Cainiao', bundleName: 'com.cainiao.wireless.hmos', category: 'life', color: '#0EA5E9', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_cainiao'), probeLinks: [] },
  { name: '华为应用市场', enName: 'AppGallery', bundleName: 'com.huawei.hmsapp.appgallery', category: 'life', color: '#E11D48', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_appgallery'), probeLinks: ['appmarket://'], isSystemBuiltIn: true },
  { name: '华为商城', enName: 'VMall', bundleName: 'com.huawei.hmos.vmall', category: 'life', color: '#DC2626', icon: $r('app.media.ic_app_shop'), brandIcon: $r('app.media.app_icon_vmall'), probeLinks: ['vmall://'], isSystemBuiltIn: true },
  { name: '图库', enName: 'Gallery', bundleName: 'com.huawei.hmos.photos', category: 'life', color: '#10B981', icon: $r('app.media.ic_app_system'), brandIcon: $r('app.media.app_icon_huawei_gallery'), probeLinks: [], isSystemBuiltIn: true },
  { name: '天气', enName: 'Weather', bundleName: 'com.huawei.hmsapp.totemweather', category: 'life', color: '#0284C7', icon: $r('app.media.ic_app_system'), brandIcon: $r('app.media.app_icon_huawei_weather'), probeLinks: [], isSystemBuiltIn: true },
  { name: '日历', enName: 'Calendar', bundleName: 'com.huawei.hmos.calendar', category: 'life', color: '#2563EB', icon: $r('app.media.ic_app_system'), brandIcon: $r('app.media.app_icon_huawei_calendar'), probeLinks: [], isSystemBuiltIn: true },
  { name: '运动健康', enName: 'Huawei Health', bundleName: 'com.huawei.hmos.health.core', category: 'life', color: '#F97316', icon: $r('app.media.ic_app_system'), brandIcon: $r('app.media.app_icon_huawei_health'), probeLinks: [], isSystemBuiltIn: true }
];

export function detectInstalledApps(): AppCatalogItem[] {
  const result: AppCatalogItem[] = [];
  for (let i = 0; i < RAW_APP_CATALOG.length; i++) {
    const src = RAW_APP_CATALOG[i];
    let probed = false;
    for (let j = 0; j < src.probeLinks.length; j++) {
      try {
        if (bundleManager.canOpenLink(src.probeLinks[j])) {
          probed = true;
          break;
        }
      } catch (e) {
        // ignore unsupported scheme error
      }
    }
    const installed = probed || src.isSystemBuiltIn === true || src.isAndroidContainer === true;
    result.push({
      name: src.name,
      enName: src.enName,
      bundleName: src.bundleName,
      category: src.category,
      color: src.color,
      icon: src.icon,
      brandIcon: src.brandIcon,
      probeLinks: src.probeLinks,
      isSystemBuiltIn: src.isSystemBuiltIn,
      isAndroidContainer: src.isAndroidContainer,
      probed: probed,
      installed: installed
    });
  }
  return result;
}
