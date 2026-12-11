local _, ns = ...
SLASH_FOREVERGOLDTRADER1 = '/fgt'
SlashCmdList.FOREVERGOLDTRADER = function(msg)
    msg = msg:match('^%s*(.-)%s*$'):lower()
    if msg == '' or msg == 'main' then
        ns.ShowMain()
    elseif msg == 'watch' then
        ns.ShowWatchlist()
    elseif msg == 'budget' then
        ns.ShowBudget()
    elseif msg == 'quick' then
        ns.ShowQuickBuy()
    elseif msg == 'gold' then
        print('FGT: Charaktervermögen: ' .. ns.FormatMoney(ns.GetMoney()))
    else
        print('FGT: /fgt öffnet den Handelsplatz · /fgt watch | /fgt budget | /fgt quick | /fgt gold')
    end
end
