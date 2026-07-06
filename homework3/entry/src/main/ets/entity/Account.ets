export class Account {
  id: string;
  name: string;
  revenue: number; // 1收入 0支出
  date: string;
  price: number;

  constructor(id: string, name: string, revenue: number, date: string, price: number) {
    this.id = id;
    this.name = name;
    this.revenue = revenue;
    this.date = date;
    this.price = price;
  }
}