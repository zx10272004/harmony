import { AccountRdbUtil } from '../database/AccountRdbUtil';
import { Account } from '../entity/Account';
import relationalStore from '@ohos.data.relationalStore';
import promptAction from '@ohos.promptAction';
import type common from '@ohos.app.ability.common';

interface SelectOption {
  value: string;
}

// 年份修改弹窗（CustomDialog 可正确关闭）
@CustomDialog
struct YearDialog {
  controller: CustomDialogController;
  @State inputYear: string = '';
  confirm?: (year: number) => void;

  aboutToAppear(): void {
    // inputYear 由调用方在创建 controller 时传入
  }

  build() {
    Column({ space: 10 }) {
      Text("请输入年份进行修改").fontSize(20).fontWeight(600)
      TextInput({ text: this.inputYear, placeholder: "2025" })
        .width(300)
        .type(InputType.Number)
        .onChange((value: string) => {
          this.inputYear = value;
        })
      Button("确认修改")
        .width(300)
        .onClick(() => {
          const n = parseInt(this.inputYear);
          // 先关闭弹窗，再触发回调修改数据，避免状态变更导致崩溃
          this.controller.close();
          if (!isNaN(n) && this.confirm) {
            this.confirm(n);
          }
        })
    }
    .width("100%")
    .height("100%")
    .justifyContent(FlexAlign.Center)
  }
}

@Entry
@Component
struct Index {
  // 顶部年月
  @State year: number = new Date().getFullYear();
  @State selectedMonth: string = `${new Date().getMonth() + 1}月`;
  @State months: SelectOption[] = [];
  // 收支统计
  @State inCome: number = 0.00;
  @State outCome: number = 0.00;
  @State currentTime: string = "";
  // 账单列表
  @State accountList: Account[] = [];
  // Sheet 弹窗变量（合并 add/update 为一个 Sheet）
  @State isShowSheet: boolean = false;
  @State sheetMode: 'add' | 'update' = 'add';
  @State name: string = "";
  @State accountPrice: number = 0.00;
  @State revenue: number = 0; // 0支出 1收入
  // 修改弹窗变量
  @State editAccount: Account | null = null;
  // 批量删除
  @State isDeleteMore: boolean = false;
  @State selectedAccount: Account[] = [];

  private isDBReady: boolean = false;
  private dataChangeCallback: (() => void) | null = null;

  aboutToAppear(): void {
    // 初始化月份下拉框
    for (let i = 0; i <= 12; i++) {
      const opt: SelectOption = {
        value: i === 0 ? "全年账单" : `${i}月`
      };
      this.months.push(opt);
    }
    // 初始化数据库并加载账单
    this.initAndLoadData();
  }

  async initAndLoadData(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const store = await AccountRdbUtil.initDB(context);
      // 防止重复注册监听器
      if (!this.isDBReady) {
        this.dataChangeCallback = () => {
          this.getAccountList(this.selectedMonth);
        };
        store.on("dataChange", relationalStore.SubscribeType.SUBSCRIBE_TYPE_LOCAL_DETAILS, this.dataChangeCallback);
        this.isDBReady = true;
      }
      await this.getAccountList(this.selectedMonth);
    } catch (err) {
      promptAction.showToast({ message: "数据库初始化失败，请重启应用" });
    }
  }

  aboutToDisappear(): void {
    // 页面销毁时移除数据库变更监听
    const store = AccountRdbUtil.getStore();
    if (store && this.isDBReady && this.dataChangeCallback) {
      store.off("dataChange", relationalStore.SubscribeType.SUBSCRIBE_TYPE_LOCAL_DETAILS, this.dataChangeCallback);
      this.dataChangeCallback = null;
      this.isDBReady = false;
    }
  }

  // 时间格式化：yyyy年mm月dd日 hh:mm:ss
  updateCurrentTime(date: Date): void {
    const y = date.getFullYear();
    const m = date.getMonth() + 1;
    const d = date.getDate();
    const h = date.getHours().toString().padStart(2, "0");
    const min = date.getMinutes().toString().padStart(2, "0");
    const s = date.getSeconds().toString().padStart(2, "0");
    this.currentTime = `${y}年${m}月${d}日 ${h}:${min}:${s}`;
  }

  // 查询账单并计算收支
  async getAccountList(month: string): Promise<void> {
    this.inCome = 0;
    this.outCome = 0;
    const list = await AccountRdbUtil.queryByMonth(this.year.toString(), month);
    this.accountList = list;
    list.forEach(item => {
      if (item.revenue === 1) {
        this.inCome += item.price;
      } else {
        this.outCome += item.price;
      }
    })
  }

  // 新增账单
  async addBill(): Promise<void> {
    if (!this.name || this.accountPrice <= 0) {
      promptAction.showToast({ message: "请填写完整备注和金额" });
      return;
    }
    const now = new Date();
    this.updateCurrentTime(now);
    try {
      await AccountRdbUtil.addAccount(this.name, this.revenue, this.currentTime, this.accountPrice);
      // 清空输入框、关闭弹窗、刷新列表
      this.name = "";
      this.accountPrice = 0;
      this.revenue = 0;
      this.isShowSheet = false;
      await this.getAccountList(this.selectedMonth);
      promptAction.showToast({ message: "添加账单成功" });
    } catch (err) {
      promptAction.showToast({ message: "添加账单失败，请重试" });
    }
  }

  // 修改账单
  async updateBill(): Promise<void> {
    if (!this.editAccount || !this.name || this.accountPrice <= 0 || !this.currentTime) {
      promptAction.showToast({ message: "请填写完整备注、金额和日期" });
      return;
    }
    try {
      await AccountRdbUtil.updateAccount(this.editAccount.id, this.name, this.revenue, this.currentTime, this.accountPrice);
      this.isShowSheet = false;
      this.editAccount = null;
      await this.getAccountList(this.selectedMonth);
      promptAction.showToast({ message: "修改成功" });
    } catch (err) {
      promptAction.showToast({ message: "修改账单失败，请重试" });
    }
  }

  // 单条删除弹窗
  async deleteSingle(account: Account): Promise<void> {
    const result = await promptAction.showDialog({
      message: "你确定删除这条账单记录吗？",
      buttons: [
        { text: "取消", color: "#666666" },
        { text: "确定", color: "#e53e3e" }
      ]
    })
    if (result.index === 1) {
      try {
        await AccountRdbUtil.deleteById(account.id);
        await this.getAccountList(this.selectedMonth);
        promptAction.showToast({ message: "删除成功" });
      } catch (err) {
        promptAction.showToast({ message: "删除失败，请重试" });
      }
    }
  }

  // 批量删除
  async batchDel(): Promise<void> {
    if (this.selectedAccount.length === 0) {
      promptAction.showToast({ message: "请先勾选要删除的账单" });
      return;
    }
    try {
      const ids = this.selectedAccount.map(item => item.id);
      await AccountRdbUtil.batchDelete(ids);
      this.selectedAccount = [];
      this.isDeleteMore = false;
      await this.getAccountList(this.selectedMonth);
      promptAction.showToast({ message: "批量删除完成" });
    } catch (err) {
      promptAction.showToast({ message: "批量删除失败，请重试" });
    }
  }

  // 年份弹窗（使用 CustomDialogController 确保可正常弹出和关闭）
  showYearDialog(): void {
    const controller = new CustomDialogController({
      builder: YearDialog({
        inputYear: this.year.toString(),
        confirm: (year: number) => {
          this.year = year;
          promptAction.showToast({ message: "修改年份成功" });
          this.getAccountList(this.selectedMonth);
        }
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      cancel: () => {}
    });
    controller.open();
  }

  // 顶部统计栏
  @Builder AccountTotal() {
    Column({ space: 10 }) {
      Text("容易记账").fontSize(30).fontColor(Color.White)
      Grid() {
        GridItem() {
          Text(`${this.year}年`)
            .fontColor(Color.White)
            .onClick(() => {
              this.showYearDialog();
            })
        }
        GridItem() { Text("收入").fontColor(Color.White) }
        GridItem() { Text("支出").fontColor(Color.White) }

        GridItem() {
          Select(this.months)
            .value(this.selectedMonth)
            .fontColor(Color.White)
            .onSelect((idx, val) => {
              this.selectedMonth = val;
              this.getAccountList(val);
            })
        }
        GridItem() { Text(`+${this.inCome.toFixed(2)}`).fontColor(Color.Green) }
        GridItem() { Text(`-${this.outCome.toFixed(2)}`).fontColor(Color.Red) }
      }
      .columnsTemplate("1fr 1fr 1fr")
      .rowsTemplate("1fr 1fr")
      .width("96%")
      .height(70)
    }
    .width("100%")
    .height(260)
    .linearGradient({ colors: [["#00A4FF", 0.0], ["#00A4FF", 0.7], ["#ffffff", 1.0]] })
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
  }

  // 账单列表
  @Builder AccountList() {
    List({ space: 10 }) {
      ForEach(this.accountList, (account: Account) => {
        ListItem() {
          Row() {
            Column({ space: 5 }) {
              Row() {
                Text(account.date).fontSize(13).fontColor(Color.Gray)
                Blank()
                Text(account.revenue === 0 ? "支出" : "收入").fontSize(13).fontColor(Color.Gray)
              }
              .width("100%")
              Row() {
                Text(account.name)
                Blank()
                Text(account.revenue === 0 ? `-${account.price}` : `+${account.price}`)
                  .fontColor(account.revenue === 0 ? Color.Red : Color.Green)
              }
              .width("100%")
            }
            .width("94%")
            // 多选删除勾选框
            if (this.isDeleteMore) {
              Blank()
              Checkbox()
                .shape(CheckBoxShape.ROUNDED_SQUARE)
                .onChange((isCheck: boolean) => {
                  if (isCheck) {
                    this.selectedAccount.push(account);
                  } else {
                    this.selectedAccount = this.selectedAccount.filter(i => i.id !== account.id);
                  }
                })
            }
          }
          .backgroundColor(Color.White)
          .padding(10)
          .borderRadius(10)
          .width("96%")
        }
        // 长按菜单：修改、多选删除
        .bindMenu([
          {
            value: "修改账单",
            action: () => {
              this.isShowSheet = true;
              this.sheetMode = 'update';
              this.editAccount = account;
              this.name = account.name;
              this.accountPrice = account.price;
              this.currentTime = account.date;
              this.revenue = account.revenue;
            }
          },
          {
            value: "多选删除",
            action: () => {
              this.isDeleteMore = true;
            }
          }
        ])
        // 左滑删除按钮
        .swipeAction({ end: this.deleteSwiper(account) })
      }, (account: Account) => account.id)
    }
    .width("100%")
    .layoutWeight(1)
  }

  // 左滑删除按钮
  @Builder deleteSwiper(account: Account) {
    Column() {
      Button({ type: ButtonType.Circle }) {
        Text("🗑")
          .fontSize(20)
          .fontColor(Color.White)
      }
      .backgroundColor(Color.Red)
      .width(40)
      .height(40)
      .margin({ right: 5 })
      .onClick(() => this.deleteSingle(account))
    }
  }

  // 新增账单弹窗
  @Builder SheetAddBuilder() {
    Column({ space: 10 }) {
      TextInput({ text: this.name, placeholder: "备注（早餐/兼职等）" })
        .onChange((value: string) => {
          this.name = value;
        })
      TextInput({ text: this.accountPrice > 0 ? this.accountPrice.toString() : "", placeholder: "金额" })
        .type(InputType.NUMBER_DECIMAL)
        .onChange((value: string) => {
          const n = parseFloat(value);
          if (!isNaN(n)) this.accountPrice = n;
        })
      Row() {
        Text(this.revenue === 0 ? "支出" : "收入")
        Toggle({ type: ToggleType.Switch, isOn: this.revenue === 1 })
          .onChange((isOn: boolean) => {
            this.revenue = isOn ? 1 : 0;
          })
      }
      Button("添加账单")
        .width("100%")
        .backgroundColor("#00A4FF")
        .onClick(() => this.addBill())
    }
    .width("100%")
    .padding(20)
  }

  // 修改账单弹窗
  @Builder SheetUpdateBuilder() {
    Column({ space: 10 }) {
      TextInput({ text: this.name, placeholder: "备注" })
        .onChange((value: string) => {
          this.name = value;
        })
      TextInput({ text: this.accountPrice.toString(), placeholder: "金额" })
        .type(InputType.NUMBER_DECIMAL)
        .onChange((value: string) => {
          const n = parseFloat(value);
          if (!isNaN(n)) this.accountPrice = n;
        })
      DatePicker()
        .width("96%")
        .height(60)
        .onDateChange((date: Date) => this.updateCurrentTime(date))
      Row() {
        Text(this.revenue === 0 ? "支出" : "收入")
        Toggle({ type: ToggleType.Switch, isOn: this.revenue === 1 })
          .onChange((isOn: boolean) => {
            this.revenue = isOn ? 1 : 0;
          })
      }
      Button("确认修改")
        .width("100%")
        .backgroundColor("#00A4FF")
        .onClick(() => this.updateBill())
    }
    .width("100%")
    .padding(20)
  }

  // 统一的 Sheet 内容 Builder（.bindSheet 必须引用 @Builder 方法，不能内联）
  @Builder SheetContent() {
    if (this.sheetMode === 'add') {
      this.SheetAddBuilder()
    } else {
      this.SheetUpdateBuilder()
    }
  }

  build() {
    Column() {
      this.AccountTotal()
      this.AccountList()

      // 底部悬浮按钮区域
      Row() {
        if (!this.isDeleteMore) {
          Button({ type: ButtonType.Circle }) {
            Text("+")
              .fontSize(30)
              .fontColor(Color.White)
              .fontWeight(FontWeight.Bold)
          }
          .width(56)
          .height(56)
          .backgroundColor("#00A4FF")
          .shadow({ radius: 12, color: "#30000000", offsetY: 4 })
          .onClick(() => {
            this.isShowSheet = true;
            this.sheetMode = 'add';
          })
        }
        if (this.isDeleteMore) {
          Button({ type: ButtonType.Circle }) {
            Text("🗑")
              .fontSize(24)
              .fontColor(Color.White)
          }
          .width(56)
          .height(56)
          .backgroundColor("#e53e3e")
          .shadow({ radius: 12, color: "#30000000", offsetY: 4 })
          .onClick(() => {
            this.batchDel();
          })
        }
      }
      .width("100%")
      .height(70)
      .justifyContent(FlexAlign.Center)
      .padding({ bottom: 15 })
    }
    .width("100%")
    .height("100%")
    .backgroundColor("#f1f3f5")
    .bindSheet($$this.isShowSheet, this.SheetContent, {
      detents: [SheetSize.MEDIUM, SheetSize.LARGE, 600],
      preferType: SheetType.BOTTOM,
      title: { title: this.sheetMode === 'add' ? "添加账单" : "修改账单" }
    })
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
  }
}