import relationalStore from '@ohos.data.relationalStore';
import type common from '@ohos.app.ability.common';
import { Account } from '../entity/Account';

const DB_NAME = "RdbAccount.db";
const TABLE_ACCOUNT = "ACCOUNT";
const SECURITY_LEVEL = relationalStore.SecurityLevel.S2;

export class AccountRdbUtil {
  private static rdbStore: relationalStore.RdbStore | null = null;

  // 初始化数据库、创建表
  static async initDB(context: common.UIAbilityContext): Promise<relationalStore.RdbStore> {
    const config: relationalStore.StoreConfig = {
      name: DB_NAME,
      securityLevel: SECURITY_LEVEL,
      encrypt: false,
      isReadOnly: false
    };
    AccountRdbUtil.rdbStore = await relationalStore.getRdbStore(context, config);
    const createSql = `
      CREATE TABLE IF NOT EXISTS ${TABLE_ACCOUNT} (
        ID INTEGER PRIMARY KEY AUTOINCREMENT,
        NAME STRING NOT NULL,
        REVENUE INTEGER,
        DATE STRING,
        PRICE NUMERIC
      )
    `;
    await AccountRdbUtil.rdbStore.executeSql(createSql);
    return AccountRdbUtil.rdbStore;
  }

  // 新增账单
  static async addAccount(name: string, revenue: number, date: string, price: number): Promise<number> {
    if (!AccountRdbUtil.rdbStore) throw new Error("数据库未初始化");
    const bucket: relationalStore.ValuesBucket = {
      NAME: name,
      REVENUE: revenue,
      DATE: date,
      PRICE: price
    };
    return await AccountRdbUtil.rdbStore.insert(TABLE_ACCOUNT, bucket);
  }

  // 修改账单
  static async updateAccount(id: string, name: string, revenue: number, date: string, price: number): Promise<number> {
    if (!AccountRdbUtil.rdbStore) throw new Error("数据库未初始化");
    const bucket: relationalStore.ValuesBucket = {
      NAME: name,
      REVENUE: revenue,
      DATE: date,
      PRICE: price
    };
    const predicates = new relationalStore.RdbPredicates(TABLE_ACCOUNT);
    predicates.equalTo("ID", id);
    return await AccountRdbUtil.rdbStore.update(bucket, predicates);
  }

  // 根据ID删除单条
  static async deleteById(id: string): Promise<number> {
    if (!AccountRdbUtil.rdbStore) throw new Error("数据库未初始化");
    const predicates = new relationalStore.RdbPredicates(TABLE_ACCOUNT);
    predicates.equalTo("ID", id);
    return await AccountRdbUtil.rdbStore.delete(predicates);
  }

  // 批量删除多条
  static async batchDelete(ids: string[]): Promise<void> {
    if (!AccountRdbUtil.rdbStore) throw new Error("数据库未初始化");
    if (ids.length === 0) return;
    const predicates = new relationalStore.RdbPredicates(TABLE_ACCOUNT);
    predicates.in("ID", ids);
    await AccountRdbUtil.rdbStore.delete(predicates);
  }

  // 对外暴露 rdbStore（用于页面注册/注销 dataChange 监听）
  static getStore(): relationalStore.RdbStore | null {
    return AccountRdbUtil.rdbStore;
  }

  // 按年月筛选账单
  static async queryByMonth(year: string, month: string): Promise<Account[]> {
    if (!AccountRdbUtil.rdbStore) throw new Error("数据库未初始化");
    const predicates = new relationalStore.RdbPredicates(TABLE_ACCOUNT);
    // 使用 "年份年月份" 精确匹配，避免 "1月" 误匹配到 "11月"
    if (month !== "全年账单") {
      predicates.contains("DATE", `${year}年${month}`);
    } else {
      predicates.contains("DATE", `${year}年`);
    }
    const resultSet = await AccountRdbUtil.rdbStore.query(predicates);
    const list: Account[] = [];
    try {
      while (resultSet.goToNextRow()) {
        const id = resultSet.getString(resultSet.getColumnIndex("ID"));
        const name = resultSet.getString(resultSet.getColumnIndex("NAME"));
        const revenue = resultSet.getLong(resultSet.getColumnIndex("REVENUE"));
        const date = resultSet.getString(resultSet.getColumnIndex("DATE"));
        const price = resultSet.getDouble(resultSet.getColumnIndex("PRICE"));
        list.push(new Account(id, name, revenue, date, price));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  static close() {
    if (AccountRdbUtil.rdbStore) {
      AccountRdbUtil.rdbStore.close();
      AccountRdbUtil.rdbStore = null;
    }
  }
}