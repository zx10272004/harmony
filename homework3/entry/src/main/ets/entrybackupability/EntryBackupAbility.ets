import { hilog } from '@kit.PerformanceAnalysisKit';
import { BackupExtensionAbility, BundleVersion } from '@kit.CoreFileKit';
import { AccountRdbUtil } from '../database/AccountRdbUtil';

const DOMAIN = 0x0000;

export default class EntryBackupAbility extends BackupExtensionAbility {
  async onBackup() {
    hilog.info(DOMAIN, 'testTag', 'onBackup ok');
    // 备份前关闭数据库，确保数据落盘
    try {
      AccountRdbUtil.close();
      hilog.info(DOMAIN, 'testTag', 'onBackup: 数据库已关闭，等待系统备份数据文件');
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'onBackup 关闭数据库失败: %{public}s', JSON.stringify(err));
    }
  }

  async onRestore(bundleVersion: BundleVersion) {
    hilog.info(DOMAIN, 'testTag', 'onRestore ok %{public}s', JSON.stringify(bundleVersion));
    // 数据恢复后 App 会重新启动，EntryAbility.onWindowStageCreate 会重新初始化数据库
  }
}