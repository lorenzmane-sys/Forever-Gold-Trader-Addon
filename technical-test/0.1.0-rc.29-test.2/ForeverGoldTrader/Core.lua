local _, ns = ...
SLASH_FOREVERGOLDTRADER1 = '/fgt'
SlashCmdList.FOREVERGOLDTRADER = function(msg)
    msg = msg:match('^%s*(.-)%s*$'):lower()
    if msg == '' or msg == 'main' then ns.ShowMain()
    elseif msg == 'budget' then ns.ShowBudget()
    elseif msg == 'quick' then ns.ShowQuickBuy()
    elseif msg == 'craft' then ns.ShowCraftingCalculator()
    elseif msg == 'disenchant' then ns.ShowDisenchantCalculator()
    elseif msg == 'gold' then print('FGT: Goldanzeige: ' .. ns.FormatMoney(ns.GetMoney()))
    else print('FGT technical test: /fgt | budget | quick | craft | disenchant | gold') end
end
