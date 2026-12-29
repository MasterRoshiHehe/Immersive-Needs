# usage: gen_food.py <data/items folder of gta6-runtime-hashes> <output file>
import csv,re,sys
D=sys.argv[1].rstrip('/')+'/'
rows={}
for f in ('consumables','fees','other'):
    for r in csv.DictReader(open(D+f+'.tsv',encoding='utf8'),delimiter='\t'):
        n=r['item']
        if re.search(r'_(FOOD|DRINK|MEAL)_',n) and not re.search('CONDIMENT|GROUNDS|_PACK_|RAW_MEAT|CLUB_FAST|CEREAL',n) or 'CEREAL' in n: rows[r['hash']]=(n,r['name_en'])
def kind(n):
    s=re.search
    drinkword='COFFEE$|COFFEE_|CAPUCCINO|ORANGE_JUICE|MILKSHAKE|_MEAL_'
    if '_DRINK_' in n:
        return 'shake' if s('MILKSHAKE|SMOOTHIE|PROTEIN',n) else 'drink' if 'ROOT_BEER' in n else 'alcohol' if s('BEER|WINE|CHAMPAGNE|WHISK|VODKA|RUM|TEQUILA|MARTINI|GIN_|COGNAC|DAIQUIRI|HURRICANE|LAGOON|LONG_ISLAND|MAI_TAI|MARGARITA|MIMOSA|MOJITO|MUDSLIDE|OLD_FASH|BLOODY|SNOWBIRD|SPRITZ|CANDYSHOT',n) else 'drink'
    if s('GUMBALL|CANDY_BAR|CHIPS|ICE_POP',n): return 'snack'
    if s('FRUIT|APPLE',n): return 'fruit'
    if s('DONUT|CAKE|ICE_CREAM|CROISSANT',n): return 'sweet'
    if s('ENERGY_BAR|FOOD_CANDY_0|JERKY|PEANUT|CEREAL',n): return 'bar'
    if s('FEE_MEAL|_MEAL_|WAFFLE.*(COFFEE|JUICE)|MUFFIN_CAPUC|SANDWICH_MILKSHAKE|ROSITA',n): return 'menu' if not s('READY_MEAL',n) else 'meal'
    if s('BURGER|PIZZA|TACO|BALL|CLUCKLESS|ROOSTER|SUB_|CUBAN|NOODLES|MAC_AND|PAELLA|RAVIOLI|SURF|WAFFLE',n): return 'meal'
    return 'light'
out={}
for h,(n,e) in rows.items(): out.setdefault(kind(n),[]).append((n,h,e))
L=['--!strict','-- Immersive Needs: what each food and drink of the game is (item code -> kind). What a kind is worth is in immersive_needs.luau.',
'-- Item codes and names: shyncf-source/gta6-runtime-hashes 0.1.11 (facts read from the running game).','','return {']
for k in sorted(out):
    L.append('\t-- '+k)
    for n,h,e in sorted(out[k]): L.append('\t[0x%s] = "%s", -- %s'%(h,k,e or n.lower()))
L+=['} :: { [number]: string }','']
open(sys.argv[2],'w',encoding='utf8').write('\n'.join(L))
for k in out: print(k,len(out[k]),sorted({re.sub(r'^(FEE|CONSUMABLE)_','',n) for n,_,_ in out[k]})[:60] if k in('light','meal','menu','bar','alcohol') else '')
