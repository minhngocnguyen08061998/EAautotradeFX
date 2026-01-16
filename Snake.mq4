long MAGIC = 20221111;
double LOT_MIN = 0.01;
double POINT = Point();
string PAIR = Symbol();
double PIP = 10 * POINT;
double PIP_4 = 4 * PIP;
double PIP_10 = 10 * PIP; // hơn 12pip thì mở STOP tại 10pip / trailing 3pip
double PIP_12 = 12 * PIP; 
double PIP_100 = 100 * PIP; // khoảng cách mở lệnh cứu 100pip
double _goodProfit = 0, _maxLost = 0, orderTP = 0, _currentProfit= 0, _lots = 0;
long orderType, maxOrder, _account = 0;
int second = 0;
bool isActive;

void OnTimer() {
	if (_account == 0) _account = AccountNumber();
	_goodProfit = 0; orderType = 0; maxOrder = 0; orderTP = 0; _currentProfit = 0; _lots = 0;
	long orders = 0, waitOrder = 0;
	double maxOrderPrice = 0, maxOrderLot = 0;
	bool existDiff = false;
	for (int i = OrdersTotal() - 1; i >= 0; i--) {
		if (!OrderSelect(i, SELECT_BY_POS) || MAGIC != OrderMagicNumber()) continue;
		long orderTypeTmp = OrderType();
		if (orderTypeTmp == OP_BUY || orderTypeTmp == OP_SELL) {
			if (PAIR != OrderSymbol()) {
				existDiff = true;
				continue;
			}

			orders++;
			orderType = OrderType();
			orderTP = OrderStopLoss();
			double profit = OrderProfit();
			_currentProfit += profit;
			if (profit > 0) _goodProfit += profit;
			double lots = OrderLots();
			_lots += lots;
			if (maxOrderLot < lots) {
				maxOrder = OrderTicket();
				maxOrderPrice = OrderOpenPrice();
				maxOrderLot = lots;
			}
		} else if ((orderTypeTmp == OP_BUYSTOP || orderTypeTmp == OP_SELLSTOP) && PAIR == OrderSymbol()) {
			orderType = OrderType();
			waitOrder = OrderTicket();
			maxOrderPrice = OrderOpenPrice();
		}
	}
	if (_maxLost > _currentProfit) _maxLost = _currentProfit;

	if (existDiff) { // nếu chart khác đang có lệnh
		if (waitOrder != 0 && !OrderDelete(waitOrder)) printf("ROBOT: Xóa lenh STOP thất bại (999)! " + GetLastError());
		CloseAll("ROBOT: 999");
		return;
	}

	if (waitOrder == 0) { // Chưa có lệnh chờ
		if (orders == 0) { // Chưa có lệnh thực thi luôn
			if (!isActive)
			{			
				string url = "https://dinogon.myddns.me/api/forex/check/" + _account;
				string emptyStr = "";
				char data[];
				isActive = WebRequest("GET", url, emptyStr, 0, data, data, emptyStr) == 200;
				if (isActive)
					UpdateInformation();
				else
					printf("CheckAccount " + _account + " thất bại!");
			}
			if (isActive && Ask < iEnvelopes(PAIR, PERIOD_M15, PERIOD_M15, MODE_LWMA, 0, PRICE_LOW, 0.11, MODE_LOWER, 0)) { // số an toàn là 0.33
				if (!OrderSend(PAIR, OP_BUYSTOP, LOT_MIN, Ask + PIP_10, 1, 0, 0, NULL, MAGIC))
					printf("ROBOT: Đat lenh BUYSTOP thất bại! " + GetLastError());
				isActive = false; // cần lấy lại active
			} else if (isActive && Bid > iEnvelopes(PAIR, PERIOD_M15, PERIOD_M15, MODE_LWMA, 0, PRICE_HIGH, 0.11, MODE_UPPER, 0)) { // số an toàn là 0.33
				if (!OrderSend(PAIR, OP_SELLSTOP, LOT_MIN, Bid - PIP_10, 1, 0, 0, NULL, MAGIC));
					printf("ROBOT: Đat lenh SELLSTOP thất bại! " + GetLastError());
				isActive = false; // cần lấy lại active
			}
		} else { // Đã có lệnh thực thi rồi
			if (orders == 1 && maxOrderLot != LOT_MIN && _currentProfit >= 0) { // lệnh tồn lại sau khi cắt
				CloseAll("-1");
				return;
			}
			if (orderType == OP_BUY) { // Dự đoán đi lên
				if (orders == 1 && maxOrderLot == LOT_MIN && Bid - PIP_12 >= maxOrderPrice) { // là lệnh đầu tiên đúng là lên
					if (orderTP == 0) { // chưa có TP
						if (OrderModify(maxOrder, 0, Bid - PIP_10, 0, 0, Blue)) printf("ROBOT: Đat TP thành công!");
						else printf("ROBOT: Đat TP thất bại! " + GetLastError());
						return;
					} else if (Bid - PIP_4 >= orderTP) { // đã có TP, tiếp tục trailing hướng lên
						if (OrderModify(maxOrder, 0, orderTP + PIP, 0, 0, Blue)) printf("ROBOT: Trailing TP thành công!");
						else printf("ROBOT: Trailing TP thất bại! " + GetLastError());
						return;
					}
				}
				if (Ask <= maxOrderPrice - PIP_100) { // Xuống dưới 1 khoảng nhất định -> mở lệnh tiếp
					if (OrderSend(PAIR, OP_BUY, maxOrderLot + LOT_MIN, Ask, 1, 0, 0, NULL, MAGIC)) printf("ROBOT: Mở thêm lenh BUY thành công!");
					else printf("ROBOT: Mở thêm lenh BUY thất bại! " + GetLastError());
				} else if (orders >= 2) SkiningSnake(); // Lột da
			} else { // OP_SELL Dự đoán đi xuống
				if (orders == 1 && maxOrderLot == LOT_MIN && Ask + PIP_12 <= maxOrderPrice) { // là lệnh đầu tiên đúng là xuống
					if (orderTP == 0) { // chưa có TP
						if (OrderModify(maxOrder, 0, Ask + PIP_10, 0, 0, Blue)) printf("ROBOT: Đat TP thành công!");
						else printf("ROBOT: Đat TP thất bại! " + GetLastError());
						return;
					} else if (Ask + PIP_4 <= orderTP) { // đã có TP, tiếp tục trailing hướng xuống
						if (OrderModify(maxOrder, 0, orderTP - PIP, 0, 0, Blue)) printf("ROBOT: Trailing TP thành công!");
						else printf("ROBOT: Trailing TP thất bại! " + GetLastError());
						return;
					}
				}
				if (Bid >= maxOrderPrice + PIP_100) { // Lên hơn 1 khoảng nhất định -> mở lệnh tiếp
					if (OrderSend(PAIR, OP_SELL, maxOrderLot + LOT_MIN, Bid, 1, 0, 0, NULL, MAGIC)) printf("ROBOT: Mở thêm lenh SELL thành công!");
					else printf("ROBOT: Mở thêm lenh SELL thất bại! " + GetLastError());
				} else if (orders >= 2) SkiningSnake(); // Lột da
			}
		}
	} else if (orderType == OP_BUYSTOP || orderType == OP_SELLSTOP) { // Đang có lệnh chờ
		if (orderType == OP_BUYSTOP && Ask + PIP_12 < maxOrderPrice) {
			if (OrderModify(waitOrder, Ask + PIP_10, 0, 0, 0)) printf("ROBOT: Sua lenh BUYSTOP thành công!");
			else printf("ROBOT: Sua lenh BUYSTOP thất bại! " + GetLastError());
		}
		if (orderType == OP_SELLSTOP && Bid - PIP_12 > maxOrderPrice) {
			if (OrderModify(waitOrder, Bid - PIP_10, 0, 0, 0)) printf("ROBOT: Sua lenh SELLSTOP thành công!");
			else printf("ROBOT: Sua lenh SELLSTOP thất bại! " + GetLastError());
		}
	}

	double balance = AccountInfoDouble(ACCOUNT_BALANCE);
	Comment("Balance: " + string(balance)
			+ "\nEquity: " + string(AccountInfoDouble(ACCOUNT_EQUITY))
			+ "\nProfit: " + string(_currentProfit)
			+ "\nMax Lost: " + string(_maxLost) + " (" + string(NormalizeDouble(_maxLost * 100 / balance, 2)) + "%)");
}

void CloseAll(string index) {
	bool exist = false;
	for (int i = OrdersTotal() - 1; i >= 0; i--) {
		if (!OrderSelect(i, SELECT_BY_POS) || MAGIC != OrderMagicNumber() || PAIR != OrderSymbol()) continue;
		exist = true;
		if (!OrderClose(OrderTicket(), OrderLots(), OrderType() == OP_BUY ? Bid : Ask, 1)) printf("ROBOT: Đóng lenh thất bại! " + GetLastError());
	}
	if (exist) printf("ROBOT: CLOSE ALL! -> " + index);
}

void CloseGoodAll() {
	bool exist = false;
	for (int i = OrdersTotal() - 1; i >= 0; i--) {
		if (!OrderSelect(i, SELECT_BY_POS) || MAGIC != OrderMagicNumber() || PAIR != OrderSymbol() || OrderProfit() <= 0) continue;
		exist = true;
		if (!OrderClose(OrderTicket(), OrderLots(), OrderType() == OP_BUY ? Bid : Ask, 1)) printf("ROBOT: Đóng lenh thất bại! " + GetLastError());
	}
	if (exist) printf("ROBOT: CLOSE GOOD ALL!");
}

void UpdateInformation() {
	double balance = AccountInfoDouble(ACCOUNT_BALANCE);
	string url = string(_account)
				+ "-" + string(balance * 100)
				+ "-" + string(AccountInfoDouble(ACCOUNT_EQUITY) * 100)
				+ "-" + string(_lots * 100)
				+ "-" + string(_currentProfit * 100)
				+ "-" + string(NormalizeDouble(_maxLost * 100 / balance, 0))
				+ "-" + string(IsDemo());
	string emptyStr = "";
	char data[];
	url = "https://dinogon.myddns.me/api/forex/write/" + url;
	if (WebRequest("GET", url, emptyStr, 0, data, data, emptyStr) != 200)
		printf("Cập nhật thông tin thất bại");
}

void SkiningSnake() {
	// nếu tổng là 2 -> 1 lệnh thì 2 cứu 1
	// nếu tổng là 3 -> 1 lệnh thì 3 cứu 1
	// nếu tổng là 4 -> 2 lệnh thì 4 + 3 cứu 1/2
	// nếu tổng là 5 -> 2 lệnh thì 5 + 4 + 3 cứu 1/2
	// nếu tổng là 6 -> 3 lệnh thì 6 + 5 + 4 cứu 1/2/3
	// nếu tổng là 7 -> 3 lệnh thì 7 + 6 + 5 + 4 cứu 1/2/3
	int half = OrdersTotal() / 2;
	double minLot = 0;
	for (int i = 0; i < half; i++) {
		if (!OrderSelect(i, SELECT_BY_POS) || MAGIC != OrderMagicNumber() || PAIR != OrderSymbol()) continue;
		double currentProfit = OrderProfit();
		if (currentProfit > 0) continue;

		long ticket = OrderTicket();
		double lots = OrderLots();
		if (_goodProfit + currentProfit >= 0) { // Có thể cắt nguyên 1 lệnh
			printf("ROBOT: Cuu ca lenh " + string(ticket));
			if (!OrderClose(ticket, lots, orderType == OP_BUY ? Bid : Ask, 1)) printf("ROBOT: Cứu lenh thất bại! " + GetLastError());
			CloseGoodAll();
			break;
		} else if (lots > LOT_MIN) { // có thể đóng từng phần 0.01
			double currentProfitPerLotDefault = currentProfit / lots / 100; // giá trị từng 0.01 lot
			double profitCanSave = 0;
			double lotsCanSave = 0;
			while (profitCanSave + currentProfitPerLotDefault + _goodProfit >= 0) {
				profitCanSave += currentProfitPerLotDefault;
				lotsCanSave += LOT_MIN;
			}
			if (lotsCanSave == 0) continue;
			printf("ROBOT: Cứu 1 phần lenh " + string(ticket) + " : " + string(lotsCanSave) + "/" + string(lots) + " lots");
			if (!OrderClose(ticket, lotsCanSave, orderType == OP_BUY ? Bid : Ask, 1)) printf("ROBOT: Cứu lenh thất bại! " + GetLastError());
			CloseGoodAll();
			break;
		}
	}
}

int OnInit(){EventSetTimer(1);return(INIT_SUCCEEDED);}
void OnDeinit(const int reason){EventKillTimer();}
void OnTick(){}