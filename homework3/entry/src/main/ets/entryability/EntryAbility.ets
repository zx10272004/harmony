import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import type common from '@ohos.app.ability.common';
import { AccountRdbUtil } from '../database/AccountRdbUtil';
const DOMAIN = 0x0001;
interface CodeError extends Error {
  code: number;
}
export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, "billTag", "setColorMode error: %s", JSON.stringify(err));
    }
  }

  // 初始化数据库方法
  private async rdbStoreInitAndTableCreate(context: common.UIAbilityContext) {
    try {
      await AccountRdbUtil.initDB(context);
      hilog.info(DOMAIN, "billTag", "数据库&表创建成功");
    } catch (err) {
      hilog.error(DOMAIN, "billTag", "数据库初始化失败: %s", JSON.stringify(err));
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // 初始化数据库（add event listener for the async result）
    this.rdbStoreInitAndTableCreate(this.context)
      .then(() => {
        hilog.info(DOMAIN, "billTag", "数据库初始化完成，加载页面");
      })
      .catch((err: Error) => {
        hilog.error(DOMAIN, "billTag", "数据库初始化失败，页面仍将加载: %s", JSON.stringify(err));
      });
    windowStage.loadContent("pages/Index", (err: CodeError | null) => {
      if (err?.code) {
        hilog.error(DOMAIN, "billTag", "页面加载失败: %s", JSON.stringify(err));
        return;
      }
    });
  }

  onWindowStageDestroy(): void {
    AccountRdbUtil.close();
  }

  onDestroy(): void {}
  onForeground(): void {}
  onBackground(): void {}
}