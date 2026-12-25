-- Painel do Carro: painel de instrumentos por categoria de veículo (GTA VI 1.0.2.1, VODKA / VISE).
--
-- Dados reais do jogo: velocidade, giro, combustível, saúde do motor/lataria, freio de mão, setas, faróis e cinto.
-- Simulados pelo mod: temperatura, ABS e neblina (o jogo não oferece leitura confirmada).
-- Combustível: só mostramos o tanque do jogo. Abastecer, pane seca e postos são os originais do GTA VI.
-- A marcha é estimada pelas quedas de giro.
--
-- Cada tipo de carro tem o seu painel, sempre o mesmo.
--
-- Teclas (troque em KEYS). Todas livres no bindings.ini padrão do VODKA:
--   ,  seta esquerda      .  seta direita      M  pisca-alerta
--   B  cinto (preso: não sai do carro e a batida machuca menos)
--   T  farol: baixo > alto > desligado         Z  neblina (só no painel)
--   -  tranca / destranca o carro (também a pé, até 25 m)
--   P  ajuste: setas movem, , e . mudam o tamanho, letras ligam opções; P de novo guarda e sai
--
-- Escrito no subconjunto comum de Lua e Luau para os testes rodarem em lua.exe (ver teste/).

local KEYS = { esq = 0xBC, dir = 0xBE, alerta = 0x4D, cinto = 0x42, farol = 0x54, neblina = 0x5A, painel = 0x50, tranca = 0xBD }
local SAIR = 0x46                    -- F, a tecla do VODKA para sair do carro (só para mostrar o aviso)
local INPUT_VEH_EXIT = 0xFEFAB9B4    -- comando do jogo "sair do veículo"
local ANIMACAO = false               -- gesto de pôr o cinto: no jogo o braço ainda não obedece, então fica desligado
local DIR = "painel_carro/"
local MPH = 0.621371
local NOMES = { esportivo = "Esportivo", seda = "Sedã", utilitario = "Utilitário", classico = "Clássico" }
-- Classes de veículo na numeração do GTA V. Os três testes no VI deram o tipo esperado.
local CLASSE = { [0] = "seda", [1] = "seda", [2] = "utilitario", [3] = "seda", [4] = "classico", [5] = "classico", [6] = "esportivo", [7] = "esportivo",
	[8] = "esportivo", [9] = "utilitario", [10] = "utilitario", [11] = "utilitario", [12] = "utilitario", [17] = "utilitario", [20] = "utilitario" }

-- <layout: gerado por arte/gera.py>
local LAYOUT = {
	esportivo = { w=466, h=356, rpmmax=9, itens = {
		{k="leds",v="rpm",de=0.6,ate=0.9,r=4.2,pontos={{38.5,95.8},{52.7,73.7},{70.4,54.3},{91.1,38.1},{114.1,25.5},{139.0,16.9},{164.9,12.5},{191.1,12.5},{217.0,16.9},{241.9,25.5},{264.9,38.1},{285.6,54.3},{303.3,73.7},{317.5,95.8}}},
		{k="icone",id="setaE",x=118,y=78,s=26,cor={0.275,0.941,0.541}},
		{k="icone",id="setaD",x=212,y=78,s=26,cor={0.275,0.941,0.541}},
		{k="icone",id="baixa",x=137,y=104,s=22,cor={0.275,0.941,0.541}},
		{k="icone",id="alta",x=167,y=104,s=22,cor={0.31,0.616,1}},
		{k="icone",id="neblina",x=197,y=104,s=22,cor={1,0.69,0.18}},
		{k="icone",id="abs",x=84,y=146,s=22,cor={1,0.69,0.18}},
		{k="icone",id="freio",x=110,y=146,s=22,cor={1,0.227,0.227}},
		{k="icone",id="motor",x=222,y=146,s=22,cor={1,0.69,0.18}},
		{k="icone",id="cinto",x=248,y=146,s=22,cor={1,0.227,0.227}},
		{k="cadeado",x=112,y=214,s=24,cor={0.275,0.941,0.541}},
		{k="icone",id="temp",x=142,y=214,s=24,cor={1,0.227,0.227}},
		{k="icone",id="comb",x=377,y=132,s=22,cor={1,0.69,0.18}},
		{k="ponteiro",v="rpm",cx=178,cy=170,r0=40,r1=124,a0=-155,a1=85,cor={1,1,1},w=4,maxk=9,maxm=9,cubo=0,cuboCor={0.067,0.067,0.078}},
		{k="texto",v="marcha",x=178,y=170,tam=38,cor={1,1,1},al="c",larg=0},
		{k="digitos",v="vel",set="f",x=206,y=214,w=84,h=112,passo=70,n=3,cor={0.553,1,0.753},apagado=0.16},
		{k="ponteiro",v="comb",cx=388,cy=104,r0=8,r1=44,a0=-120,a1=120,cor={1,1,1},w=3,maxk=1,maxm=1,cubo=0,cuboCor={0.067,0.067,0.078}},
		{k="musica",x=214,y=342,s=14,cor={0.812,0.847,0.831},tam=13,larg=220},
	} },
	seda = { w=580, h=304, rpmmax=8, itens = {
		{k="icone",id="setaE",x=188,y=14,s=28,cor={0.275,0.941,0.541}},
		{k="icone",id="setaD",x=262,y=14,s=28,cor={0.275,0.941,0.541}},
		{k="cadeado",x=227,y=16,s=24,cor={0.275,0.941,0.541}},
		{k="motor",x=191,y=54,w=94,h=66},
		{k="texto",v="motorPct",x=238,y=134,tam=16,cor="saude",al="c",larg=0},
		{k="icone",id="baixa",x=190,y=156,s=24,cor={0.275,0.941,0.541}},
		{k="icone",id="alta",x=226,y=156,s=24,cor={0.31,0.616,1}},
		{k="icone",id="neblina",x=262,y=156,s=24,cor={1,0.69,0.18}},
		{k="icone",id="cinto",x=190,y=190,s=24,cor={1,0.227,0.227}},
		{k="icone",id="freio",x=226,y=190,s=24,cor={1,0.227,0.227}},
		{k="icone",id="abs",x=262,y=190,s=24,cor={1,0.69,0.18}},
		{k="icone",id="motor",x=190,y=224,s=24,cor={1,0.69,0.18}},
		{k="icone",id="comb",x=226,y=224,s=24,cor={1,0.69,0.18}},
		{k="icone",id="temp",x=262,y=224,s=24,cor={1,0.227,0.227}},
		{k="barra",v="lataria",x=190,y=262,w=98,h=6,n=8,modo="saude"},
		{k="digitos",v="vel",set="s",x=374,y=220,w=24,h=38,passo=34,n=3,cor={0.027,0.035,0.043},apagado=0.12},
		{k="texto",v="marcha",x=420,y=192,tam=34,cor={1,0.165,0.141},al="c",larg=0},
		{k="ponteiro",v="temp",cx=104,cy=76,r0=-11,r1=47,a0=-122,a1=122,cor={1,0.227,0.204},w=3.4,maxk=1,maxm=1,cubo=0,cuboCor={0.067,0.067,0.078}},
		{k="ponteiro",v="comb",cx=104,cy=212,r0=-11,r1=46,a0=-118,a1=118,cor={1,0.227,0.204},w=3.4,maxk=1,maxm=1,cubo=0,cuboCor={0.067,0.067,0.078}},
		{k="ponteiro",v="rpm",cx=420,cy=142,r0=-26,r1=112,a0=-122,a1=122,cor={1,0.227,0.204},w=5,maxk=8,maxm=8,cubo=0,cuboCor={0.067,0.067,0.078}},
		{k="musica",x=190,y=288,s=13,cor={0.765,0.788,0.824},tam=12,larg=140},
	} },
	utilitario = { w=620, h=312, rpmmax=6, itens = {
		{k="icone",id="setaE",x=126,y=66,s=28,cor={0.275,0.941,0.541}},
		{k="icone",id="setaD",x=158,y=66,s=28,cor={0.275,0.941,0.541}},
		{k="icone",id="baixa",x=62,y=98,s=23,cor={0.275,0.941,0.541}},
		{k="icone",id="alta",x=88,y=98,s=23,cor={0.31,0.616,1}},
		{k="icone",id="neblina",x=114,y=98,s=23,cor={1,0.69,0.18}},
		{k="icone",id="abs",x=60,y=130,s=23,cor={1,0.69,0.18}},
		{k="icone",id="freio",x=60,y=158,s=23,cor={1,0.227,0.227}},
		{k="icone",id="motor",x=204,y=118,s=26,cor={1,0.69,0.18}},
		{k="icone",id="cinto",x=206,y=150,s=24,cor={1,0.227,0.227}},
		{k="icone",id="comb",x=78,y=198,s=24,cor={1,0.69,0.18}},
		{k="icone",id="temp",x=106,y=198,s=24,cor={1,0.227,0.227}},
		{k="cadeado",x=134,y=198,s=24,cor={0.275,0.941,0.541}},
		{k="ponteiro",v="rpm",cx=156,cy=152,r0=38,r1=122,a0=-150,a1=82,cor={1,1,1},w=4,maxk=6,maxm=6,cubo=0,cuboCor={0.067,0.067,0.078}},
		{k="texto",v="marcha",x=156,y=152,tam=36,cor={1,1,1},al="c",larg=0},
		{k="digitos",v="vel",set="f",x=196,y=184,w=84,h=112,passo=70,n=3,cor={1,0.753,0.384},apagado=0.16},
		{k="texto",v="rumo",x=512,y=34,tam=17,cor={1,0.753,0.384},al="c",larg=0},
		{k="motor",x=458,y=60,w=108,h=76},
		{k="texto",v="motorPct",x=512,y=154,tam=18,cor="saude",al="c",larg=0},
		{k="barra",v="comb",x=508,y=203,w=74,h=9,n=10,modo="comb"},
		{k="barra",v="temp",x=508,y=229,w=74,h=9,n=10,modo="temp"},
		{k="barra",v="lataria",x=508,y=255,w=74,h=9,n=10,modo="saude"},
		{k="musica",x=446,y=290,s=13,cor={0.875,0.894,0.902},tam=12,larg=140},
	} },
	classico = { w=640, h=300, rpmmax=8, itens = {
		{k="texto",v="odo",x=140,y=225,tam=16,cor={0.078,0.055,0.016},al="odo",larg=0},
		{k="texto",v="marcha",x=500,y=222,tam=32,cor={1,0.165,0.141},al="c",larg=0},
		{k="ponteiro",v="comb",cx=320,cy=80,r0=-8,r1=42,a0=-66,a1=66,cor={1,0.227,0.204},w=3,maxk=1,maxm=1,cubo=0,cuboCor={0.067,0.067,0.078}},
		{k="ponteiro",v="temp",cx=320,cy=158,r0=-8,r1=42,a0=-66,a1=66,cor={1,0.227,0.204},w=3,maxk=1,maxm=1,cubo=0,cuboCor={0.067,0.067,0.078}},
		{k="ponteiro",v="vel",cx=140,cy=144,r0=-24,r1=110,a0=-128,a1=128,cor={1,0.227,0.204},w=4.6,maxk=220,maxm=140,cubo=0,cuboCor={0.067,0.067,0.078}},
		{k="ponteiro",v="rpm",cx=500,cy=144,r0=-24,r1=110,a0=-128,a1=128,cor={1,0.227,0.204},w=4.6,maxk=8,maxm=8,cubo=0,cuboCor={0.067,0.067,0.078}},
		{k="icone",id="setaE",x=288,y=6,s=24,cor={0.275,0.941,0.541}},
		{k="icone",id="setaD",x=328,y=6,s=24,cor={0.275,0.941,0.541}},
		{k="motor",x=287,y=194,w=66,h=46},
		{k="texto",v="motorPct",x=320,y=250,tam=13,cor="saude",al="c",larg=0},
		{k="icone",id="baixa",x=251,y=266,s=18,cor={0.275,0.941,0.541}},
		{k="icone",id="alta",x=271,y=266,s=18,cor={0.31,0.616,1}},
		{k="icone",id="neblina",x=291,y=266,s=18,cor={1,0.69,0.18}},
		{k="icone",id="cinto",x=311,y=266,s=18,cor={1,0.227,0.227}},
		{k="icone",id="freio",x=331,y=266,s=18,cor={1,0.227,0.227}},
		{k="icone",id="motor",x=351,y=266,s=18,cor={1,0.69,0.18}},
		{k="cadeado",x=371,y=266,s=18,cor={0.275,0.941,0.541}},
	} },
}
local PAGINAS = {esportivo={808,900},seda={808,768},utilitario={808,788},classico={808,760},base={1024,524}}
local REG = {
	esportivo_k={"esportivo",2,2,582,445},
	esportivo_m={"esportivo",2,451,582,445},
	seda_k={"seda",2,2,725,380},
	seda_m={"seda",2,386,725,380},
	utilitario_k={"utilitario",2,2,775,390},
	utilitario_m={"utilitario",2,396,775,390},
	classico_k={"classico",2,2,800,375},
	classico_m={"classico",2,381,800,375},
	f0={"base",2,2,105,140},
	s0={"base",111,2,60,100},
	f1={"base",175,2,105,140},
	s1={"base",284,2,60,100},
	f2={"base",348,2,105,140},
	s2={"base",457,2,60,100},
	f3={"base",521,2,105,140},
	s3={"base",630,2,60,100},
	f4={"base",694,2,105,140},
	s4={"base",803,2,60,100},
	f5={"base",867,2,105,140},
	s5={"base",2,146,60,100},
	f6={"base",66,146,105,140},
	s6={"base",175,146,60,100},
	f7={"base",239,146,105,140},
	s7={"base",348,146,60,100},
	f8={"base",412,146,105,140},
	s8={"base",521,146,60,100},
	f9={"base",585,146,105,140},
	s9={"base",694,146,60,100},
	i_setaE={"base",758,146,60,60},
	i_setaD={"base",822,146,60,60},
	i_baixa={"base",886,146,60,60},
	i_alta={"base",950,146,60,60},
	i_neblina={"base",2,290,60,60},
	i_motor={"base",66,290,60,60},
	i_cinto={"base",130,290,60,60},
	i_freio={"base",194,290,60,60},
	i_abs={"base",258,290,60,60},
	i_comb={"base",322,290,60,60},
	i_temp={"base",386,290,60,60},
	i_trancado={"base",450,290,60,60},
	i_aberto={"base",514,290,60,60},
	i_nota={"base",578,290,60,60},
	motorao={"base",642,290,150,105},
	branco={"base",796,290,12,12},
	disco={"base",812,290,64,64},
	traco={"base",880,290,32,16},
	halo={"base",916,290,32,32},
}
local FONTES = {
	[20] = { h=21, espaco=5.0, g={[33]={952,290,10,5.0},[34]={966,290,13,8.0},[35]={983,290,17,12.0},[36]={1004,290,17,12.0},[37]={2,399,19,14.0},[38]={25,399,18,13.0},[39]={47,399,9,4.0},[40]={60,399,12,7.0},[41]={76,399,12,7.0},[42]={92,399,14,9.0},[43]={110,399,16,11.0},[44]={130,399,10,5.0},[45]={144,399,15,10.0},[46]={163,399,10,5.0},[47]={177,399,13,8.0},[48]={194,399,16,11.0},[49]={214,399,12,7.0},[50]={230,399,15,10.0},[51]={249,399,16,11.0},[52]={269,399,16,11.0},[53]={289,399,16,11.0},[54]={309,399,15,10.0},[55]={328,399,15,10.0},[56]={347,399,16,11.0},[57]={367,399,15,10.0},[58]={386,399,10,5.0},[59]={400,399,10,5.0},[60]={414,399,13,8.0},[61]={431,399,14,9.0},[62]={449,399,14,9.0},[63]={467,399,14,9.0},[64]={485,399,23,18.0},[65]={512,399,18,13.0},[66]={534,399,18,13.0},[67]={556,399,17,12.0},[68]={577,399,18,13.0},[69]={599,399,17,12.0},[70]={620,399,16,11.0},[71]={640,399,18,13.0},[72]={662,399,19,14.0},[73]={685,399,11,6.0},[74]={700,399,15,10.0},[75]={719,399,18,13.0},[76]={741,399,16,11.0},[77]={761,399,21,16.0},[78]={786,399,19,14.0},[79]={809,399,18,13.0},[80]={831,399,17,12.0},[81]={852,399,18,13.0},[82]={874,399,18,13.0},[83]={896,399,17,12.0},[84]={917,399,15,10.0},[85]={936,399,18,13.0},[86]={958,399,17,12.0},[87]={979,399,22,17.0},[88]={1005,399,16,11.0},[89]={2,424,15,10.0},[90]={21,424,16,11.0},[91]={41,424,11,6.0},[92]={56,424,13,8.0},[93]={73,424,11,6.0},[94]={88,424,15,10.0},[95]={107,424,14,9.0},[96]={125,424,11,6.0},[97]={140,424,16,11.0},[98]={160,424,16,11.0},[99]={180,424,15,10.0},[100]={199,424,16,11.0},[101]={219,424,16,11.0},[102]={239,424,11,6.0},[103]={254,424,16,11.0},[104]={274,424,16,11.0},[105]={294,424,10,5.0},[106]={308,424,10,5.0},[107]={322,424,16,11.0},[108]={342,424,11,6.0},[109]={357,424,22,17.0},[110]={383,424,16,11.0},[111]={403,424,16,11.0},[112]={423,424,16,11.0},[113]={443,424,16,11.0},[114]={463,424,14,9.0},[115]={481,424,15,10.0},[116]={500,424,12,7.0},[117]={516,424,16,11.0},[118]={536,424,15,10.0},[119]={555,424,20,15.0},[120]={579,424,15,10.0},[121]={598,424,15,10.0},[122]={617,424,15,10.0},[123]={636,424,12,7.0},[124]={652,424,11,6.0},[125]={667,424,12,7.0},[126]={683,424,15,10.0},[161]={702,424,10,5.0},[162]={716,424,15,10.0},[163]={735,424,17,12.0},[164]={756,424,17,12.0},[165]={777,424,15,10.0},[166]={796,424,11,6.0},[167]={811,424,17,12.0},[168]={832,424,13,8.0},[169]={849,424,19,14.0},[170]={872,424,12,7.0},[171]={888,424,15,10.0},[172]={907,424,15,10.0},[173]={926,424,15,10.0},[174]={945,424,19,14.0},[175]={968,424,14,9.0},[176]={986,424,12,7.0},[177]={1002,424,16,11.0},[178]={2,449,11,6.0},[179]={17,449,12,7.0},[180]={33,449,11,6.0},[181]={48,449,17,12.0},[182]={69,449,19,14.0},[183]={92,449,9,4.0},[184]={105,449,11,6.0},[185]={120,449,10,5.0},[186]={134,449,12,7.0},[187]={150,449,15,10.0},[188]={169,449,19,14.0},[189]={192,449,19,14.0},[190]={215,449,19,14.0},[191]={238,449,13,8.0},[192]={255,449,18,13.0},[193]={277,449,18,13.0},[194]={299,449,18,13.0},[195]={321,449,18,13.0},[196]={343,449,18,13.0},[197]={365,449,18,13.0},[198]={387,449,25,20.0},[199]={416,449,17,12.0},[200]={437,449,17,12.0},[201]={458,449,17,12.0},[202]={479,449,17,12.0},[203]={500,449,17,12.0},[204]={521,449,11,6.0},[205]={536,449,11,6.0},[206]={551,449,11,6.0},[207]={566,449,11,6.0},[208]={581,449,19,14.0},[209]={604,449,19,14.0},[210]={627,449,18,13.0},[211]={649,449,18,13.0},[212]={671,449,18,13.0},[213]={693,449,18,13.0},[214]={715,449,18,13.0},[215]={737,449,15,10.0},[216]={756,449,18,13.0},[217]={778,449,18,13.0},[218]={800,449,18,13.0},[219]={822,449,18,13.0},[220]={844,449,18,13.0},[221]={866,449,15,10.0},[222]={885,449,17,12.0},[223]={906,449,16,11.0},[224]={926,449,16,11.0},[225]={946,449,16,11.0},[226]={966,449,16,11.0},[227]={986,449,16,11.0},[228]={1006,449,16,11.0},[229]={2,474,16,11.0},[230]={22,474,22,17.0},[231]={48,474,15,10.0},[232]={67,474,16,11.0},[233]={87,474,16,11.0},[234]={107,474,16,11.0},[235]={127,474,16,11.0},[236]={147,474,10,5.0},[237]={161,474,10,5.0},[238]={175,474,10,5.0},[239]={189,474,10,5.0},[240]={203,474,16,11.0},[241]={223,474,16,11.0},[242]={243,474,16,11.0},[243]={263,474,16,11.0},[244]={283,474,16,11.0},[245]={303,474,16,11.0},[246]={323,474,16,11.0},[247]={343,474,15,10.0},[248]={362,474,16,11.0},[249]={382,474,16,11.0},[250]={402,474,16,11.0},[251]={422,474,16,11.0},[252]={442,474,16,11.0},[253]={462,474,15,10.0},[254]={481,474,16,11.0},[255]={501,474,15,10.0},[8211]={520,474,16,11.0},[8217]={540,474,9,4.0},[8230]={553,474,17,12.0}} },
	[44] = { h=45, espaco=12.0, g={[48]={574,474,29,24.0},[49]={607,474,20,15.0},[50]={631,474,28,23.0},[51]={663,474,28,23.0},[52]={695,474,30,25.0},[53]={729,474,29,24.0},[54]={762,474,28,23.0},[55]={794,474,27,22.0},[56]={825,474,30,25.0},[57]={859,474,28,23.0},[80]={891,474,32,27.0},[82]={927,474,34,29.0},[78]={965,474,36,31.0}} },
}
-- </layout>

local N = vise.native
local floor, abs, min, max, sin, cos, pi = math.floor, math.abs, math.min, math.max, math.sin, math.cos, math.pi

local function clamp(v, a, b)
	if v ~= v then return a end
	if v < a then return a end
	if v > b then return b end
	return v
end

-- ---- opções ------------------------------------------------------------------------------------
local function opcao(k, padrao)
	local v = vise.storage.get(k)
	if type(v) == type(padrao) then return v end
	return padrao
end
local O = {
	ligado = opcao("ligado", true), mph = opcao("mph", false), escala = opcao("escala", 0.8),
	px = opcao("px", 0.985), py = opcao("py", 0.975), sons = opcao("sons", true), cintoAuto = opcao("cintoAuto", false),
	setaAuto = opcao("setaAuto", true), anim = opcao("anim", true),
}
local function salva(k, v)
	O[k] = v
	vise.storage.set(k, v)
end

-- ---- estado ------------------------------------------------------------------------------------
local V = { vel = 0, rpm = 0, comb = 0, temp = 0, saude = 1, lataria = 1, marcha = "N", gy = 0, odo = 0, rumo = "", musica = "", tema = "seda" }
local L = {}               -- luzes do painel acesas
local aviso, avisoAte = "", 0
local visivel = false      -- escrito no tick, lido no desenho
local alfa = 0
local entrou = 0           -- quando ligou o painel (varredura dos ponteiros)
local seta, farol, neblina, cinto = nil, nil, false, false
local veh, ped, modelo = nil, nil, ""
local M = {}               -- medições do carro atual
local antes = {}           -- teclas no tick anterior
local jogoMs, jogoAt = -1, 0
local fase = false
local proxCinto, proxAviso = 0, 0
local ajuste = false
local trancados, dono = {}, nil -- carros trancados por você; último carro dirigido
local aceno = nil          -- pisca as duas setas ao trancar / destrancar
local mao = nil            -- animação do cinto em andamento
local alarmeV, alarmeAte, proxVigia = nil, 0, 0

-- cada problema vai uma vez só para o vise.log
local contado = {}
local function registra(id, s)
	if contado[id] then return end
	contado[id] = true
	vise.log("[painel] " .. s)
end
local function call(nome, sig, ...)
	local ok, a, b, c = pcall(N.call, nome, sig, ...)
	if not ok then registra(nome, nome .. " falhou: " .. tostring(a)) end
	return ok, a, b, c
end
local function num(nome, alvo, padrao)
	local ok, v = call(nome, "h->f32", alvo)
	if ok and type(v) == "number" and v == v then return v end
	return padrao
end
local function som(arq)
	if O.sons and vise.audio and vise.audio.play then pcall(vise.audio.play, DIR .. arq) end
end
local function avisa(s, seg)
	aviso, avisoAte = s, vise.time.clock() + (seg or 2.6)
end

vise.events.on("tocai.np", function(v)
	if type(v) ~= "table" then return end
	if v.playing == true and type(v.title) == "string" and v.title ~= "" then
		V.musica = v.title .. ((type(v.author) == "string" and v.author ~= "") and (" - " .. v.author) or "")
	elseif v.playing == false then
		V.musica = ""
	end
end)

-- ---- ações -------------------------------------------------------------------------------------
-- Pisca-alerta: o comando de seta do jogo só mantém um lado por vez. Para os dois, ligamos e desligamos
-- direto os grupos de luz esquerdo e direito, no ritmo do painel. liga = nil devolve as luzes ao jogo.
local GRUPOS = { 0xE91D4563, 0xF9C8D7FC }
local function luzes(v, liga)
	for _, g in ipairs(GRUPOS) do
		if liga == nil then
			call("VEHICLE::_SET_LIGHTS_TO_CONTROL_INPUT_STATE", "h,u32,b,i32,i32->", v, g, false, 0, 0)
		else
			call("VEHICLE::_SET_LIGHTS_STATE", "h,u32,b,i32,i32->", v, g, liga, 0, 0)
		end
	end
end

local function poeSeta(s)
	local era = seta
	seta = s
	M.setaRumo, M.setaVirou, M.setaReto, M.alertaF = 0, false, 0, nil
	if not veh then return end
	if era == "A" then luzes(veh, nil) end
	-- apaga antes de acender: o último comando é o que vale
	if s ~= "E" then call("VEHICLE::SET_VEHICLE_INDICATOR_LIGHTS", "h,b,b->", veh, true, false) end
	if s ~= "D" then call("VEHICLE::SET_VEHICLE_INDICATOR_LIGHTS", "h,b,b->", veh, false, false) end
	if s == "E" or s == "D" then call("VEHICLE::SET_VEHICLE_INDICATOR_LIGHTS", "h,b,b->", veh, s == "E", true) end
end

local function existe(e)
	if not e or not N.handle_valid(e) then return false end
	local ok, x = call("ENTITY::DOES_ENTITY_EXIST", "h->b", e)
	return ok and x == true
end

local function lugar(e)
	local ok, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
	if ok and type(x) == "number" and type(z) == "number" then return x, y, z end
end

local function poeCinto(v, mudo)
	cinto = v
	if ped then call("PED::SET_PED_CONFIG_FLAG", "h,i32,b->", ped, 6, v) end -- 6 = não sai pelo para-brisa
	if not mudo then
		som("fivela.wav")
		avisa(v and "Cinto afivelado: solte para sair do carro" or "Cinto solto: numa batida forte você pode ser arremessado")
	end
end

-- ---- animação do cinto -------------------------------------------------------------------------
-- O VI não tem uma animação de cinto conhecida. Fazemos a nossa girando o braço direito osso por osso
-- (vise.anim.pose), por cima do que o personagem já está fazendo:
--   1. gira cada osso 2 graus em cada eixo e mede para onde a mão foi: isso dá os eixos reais do osso;
--   2. calcula ombro e cotovelo para a mão passar pelos pontos do gesto;
--   3. no fim o braço volta para onde estava e o controle é devolvido.
-- Vetores {x, y, z} em metros: x direita, y frente, z cima do personagem.
local OSSOS = { ombro = "skel_r_upperarm", cotovelo = "skel_r_forearm", mao = "skel_r_hand", esq = "skel_l_upperarm", bacia = "skel_pelvis" }
local TESTE, ESPERA = 0.035, 3 -- giro da medição (rad) e ticks até o osso responder
-- tempo, ponto, peso da abertura do cotovelo, parado neste ponto
local PRENDE = { clique = 2.15, fim = 3.0, { 0, "casa", 0, true }, { 0.45, "frente", 0.7 }, { 0.85, "ombro", 1, true }, { 1.12, "ombro", 1, true },
	{ 1.62, "peito", 1 }, { 2.0, "fivela", 1, true }, { 2.13, "clique", 1, true }, { 2.35, "fivela", 1, true }, { 3.0, "casa", 0, true } }
local SOLTA = { clique = 0.76, fim = 2.3, { 0, "casa", 0, true }, { 0.6, "fivela", 1, true }, { 0.74, "clique", 1, true }, { 0.88, "fivela", 1, true },
	{ 1.25, "peito", 1 }, { 1.6, "solta", 1, true }, { 2.3, "casa", 0, true } }
if vise.storage.get("giroTeste") == true then -- o jogo fechou no meio da primeira tentativa
	salva("anim", false)
	vise.storage.set("giroTeste", false)
	vise.log("[painel] animação do cinto desligada: o jogo fechou durante a primeira vez que ela rodou")
end

local function soma(a, b, k) k = k or 1 return { a[1] + b[1] * k, a[2] + b[2] * k, a[3] + b[3] * k } end
local function vezes(a, k) return { a[1] * k, a[2] * k, a[3] * k } end
local function esc(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
local function vet(a, b) return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] } end
local function tam(a) return math.sqrt(esc(a, a)) end
local function unit(a) return vezes(a, 1 / max(tam(a), 1e-6)) end
-- base e matriz: três colunas. gira(B1, B0, x) leva x da base B0 para a base B1
local function gira(b1, b0, x)
	return soma(soma(vezes(b1[1], esc(b0[1], x)), b1[2], esc(b0[2], x)), b1[3], esc(b0[3], x))
end

-- eixos do osso a partir dos três testes: d[i] = eixo i x direção do braço
local function eixos(d, r, inverso)
	local p, e = {}, 0
	for i = 1, 3 do
		p[i] = vet(r, d[i])
		e = e + esc(p[i], p[i])
	end
	if e < 1 or e > 3.2 then return nil, e end -- o certo é 2
	local k = math.sqrt(2 / e) * (inverso and -1 or 1)
	local v, j = {}, 1
	for i = 1, 3 do
		p[i] = vezes(p[i], k)
		v[i] = max(0, 1 - esc(p[i], p[i]))
		if v[i] > v[j] then j = i end
	end
	local vj = math.sqrt(v[j])
	for i = 1, 3 do v[i] = i == j and vj or -esc(p[i], p[j]) / vj end
	local f = {}
	for i = 1, 3 do f[i] = soma(p[i], r, v[i]) end
	if esc(vet(f[1], f[2]), f[3]) < 0 then for i = 1, 3 do f[i] = soma(p[i], r, -v[i]) end end
	f[1] = unit(f[1])
	f[2] = unit(soma(f[2], f[1], -esc(f[1], f[2])))
	f[3] = vet(f[1], f[2])
	local sobra = 0 -- quanto as três medidas discordam entre si
	for i = 1, 3 do for k2 = 1, 3 do sobra = sobra + (esc(p[i], p[k2]) - (i == k2 and 1 or 0) + v[i] * v[k2]) ^ 2 end end
	return f, e, sobra
end

local function quat(m)
	local x, y, z, w
	local tr = m[1][1] + m[2][2] + m[3][3]
	if tr > 0 then
		local k = math.sqrt(tr + 1) * 2
		x, y, z, w = (m[3][2] - m[2][3]) / k, (m[1][3] - m[3][1]) / k, (m[2][1] - m[1][2]) / k, k / 4
	elseif m[1][1] > m[2][2] and m[1][1] > m[3][3] then
		local k = math.sqrt(1 + m[1][1] - m[2][2] - m[3][3]) * 2
		x, y, z, w = k / 4, (m[1][2] + m[2][1]) / k, (m[1][3] + m[3][1]) / k, (m[3][2] - m[2][3]) / k
	elseif m[2][2] > m[3][3] then
		local k = math.sqrt(1 + m[2][2] - m[1][1] - m[3][3]) * 2
		x, y, z, w = (m[1][2] + m[2][1]) / k, k / 4, (m[2][3] + m[3][2]) / k, (m[1][3] - m[3][1]) / k
	else
		local k = math.sqrt(1 + m[3][3] - m[1][1] - m[2][2]) * 2
		x, y, z, w = (m[1][3] + m[3][1]) / k, (m[2][3] + m[3][2]) / k, k / 4, (m[2][1] - m[1][2]) / k
	end
	if w < 0 then x, y, z, w = -x, -y, -z, -w end
	return x, y, z, w
end

-- Onde o personagem está na memória. O serviço de pose do VISE 0.9.1 procura o personagem só com a primeira
-- metade do identificador e nunca acha ("not_found"); mas aceita o endereço dele. O jogo guarda uma tabela
-- identificador -> endereço, e só a lemos: grupos de 400 bytes com 16 de controle e 16 fichas de 24
-- (identificador de 16 bytes + ponteiro). Vale para o executável 1.0.2.1; em outro, a animação não roda.
local EXE = { data = 0x6AF783D4, tam = 184995840, tabela = 0x7445E40 }
local function leMem(a, n)
	local ok, r = pcall(vise.memory.read, a, n)
	if ok and type(r) == "buffer" then r = buffer.tostring(r) end
	if ok and type(r) == "string" and #r == n then return r end
end
local function inteiro(b, i, n) -- little-endian
	local v = 0
	for k = i + n - 1, i, -1 do v = v * 256 + string.byte(b, k) end
	return v
end
local function ponteiro(a)
	local b = leMem(a, 8)
	local p = b and inteiro(b, 1, 8) or 0
	if p >= 0x10000 and p < 0x7FFFFFFF0000 then return p end
end

local inicioExe = nil
local function achaExe()
	if inicioExe then return inicioExe end
	-- o jogo ocupa 185 MB seguidos: um pulo menor que isso sempre cai dentro dele
	for a = 0x7FF000000000, 0x7FFFFFFF0000, 0xB000000 do
		if leMem(a, 2) then
			for k = 0, 2830 do
				local b = a - k * 0x10000
				local mz = leMem(b, 64)
				if not mz then break end
				if string.sub(mz, 1, 2) == "MZ" then
					local pe = leMem(b + inteiro(mz, 61, 4), 88)
					if pe and inteiro(pe, 9, 4) == EXE.data and inteiro(pe, 81, 4) == EXE.tam then
						inicioExe = b
						return b
					end
					break
				end
			end
		end
	end
end

local pedVisto, pedEm = nil, nil
local function enderecoDoPed()
	if ped == pedVisto then return pedEm end
	if not vise.memory or not vise.memory.read then return nil, "o VISE não lê a memória do jogo" end
	local exe = achaExe()
	if not exe then return nil, "esta versão do jogo não é a 1.0.2.1 conhecida" end
	local n, tab = leMem(exe + EXE.tabela, 4), ponteiro(exe + EXE.tabela + 8)
	local grupos = n and inteiro(n, 1, 4) or 0
	if grupos < 1 or grupos > 40000 or not tab then return nil, "tabela de personagens com formato inesperado" end
	for g = 0, grupos - 1, 10 do
		local b = leMem(tab + g * 400, min(10, grupos - g) * 400)
		local em = b and string.find(b, ped, 1, true)
		if em and (em - 1) % 400 >= 16 and ((em - 1) % 400 - 16) % 24 == 0 then
			local ficha = inteiro(b, em + 16, 8)
			local e = ficha > 0x10000 and ficha < 0x7FFFFFFF0000 and ponteiro(ficha + 0x18)
			local classe = e and ponteiro(e) -- todo objeto do jogo começa apontando para dentro do executável
			if classe and classe > exe and classe < exe + EXE.tam then
				pedVisto, pedEm = ped, e
				return e
			end
			return nil, "ficha do personagem inválida"
		end
	end
	return nil, string.format("personagem fora da tabela (%d grupos)", grupos)
end

local function poeOsso(osso, x, y, z, w)
	if mao.inverso then x, y, z = -x, -y, -z end
	local ok, r, motivo = pcall(vise.anim.pose.set, mao.id, osso, { rot = { x = x, y = y, z = z, w = w }, weight = 1, additive = true })
	if not ok or r == false then
		registra("pose", "o VISE recusou girar " .. osso .. ": " .. tostring(ok and motivo or r))
		return false
	end
	mao.girou = true
	return true
end

-- posições do braço em relação ao ombro direito, nos eixos do personagem
local function leBraco()
	local p = {}
	for n, i in pairs(mao.indice) do
		local ok, x, y, z = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", ped, i)
		if not ok or type(z) ~= "number" then return nil end
		ok, x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", ped, x, y, z)
		if not ok or type(z) ~= "number" then return nil end
		p[n] = { x, y, z }
	end
	local o = p.ombro
	return { braco = soma(p.cotovelo, o, -1), ante = soma(p.mao, p.cotovelo, -1), esq = soma(p.esq, o, -1), bacia = soma(p.bacia, o, -1) }
end

local function soltaMao()
	if not mao then return end
	if mao.id then pcall(vise.anim.pose.clear, mao.id) end
	if mao.semIk then call("PED::SET_PED_CAN_ARM_IK", "h,b->", ped, true) end
	if mao.primeira then
		if mao.girou then vise.storage.set("giroOk", true) end
		vise.storage.set("giroTeste", false)
	end
	mao = nil
end

-- sem animação: só o clique
local function semGesto(motivo)
	local prende = mao.prende
	registra("gesto" .. motivo, "animação do cinto não rodou: " .. motivo)
	soltaMao()
	poeCinto(prende)
end

local function comecaMedida(semIk)
	mao.n, mao.l, mao.semIk, mao.inverso = 0, {}, semIk, false
	if semIk then call("PED::SET_PED_CAN_ARM_IK", "h,b->", ped, false) end -- o braço preso ao volante não obedece
end

local function pedeCinto()
	if mao then return end
	if M.moto then avisa("Moto não tem cinto", 1.8) return end
	local pose = vise.anim and vise.anim.pose
	if not ANIMACAO or not O.anim or not pose then poeCinto(not cinto) return end
	mao = { prende = not cinto, indice = {} }
	local ok, livre = pcall(pose.is_available)
	if not ok or livre ~= true then semGesto("o VISE não está movendo ossos agora") return end
	for n, osso in pairs(OSSOS) do
		local oki, i = call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", ped, vise.joaat(osso))
		if not oki or type(i) ~= "number" or i < 0 then semGesto("osso " .. osso .. " não encontrado") return end
		mao.indice[n] = i
	end
	local motivo
	mao.id, motivo = enderecoDoPed()
	if not mao.id then semGesto(motivo) return end
	if vise.storage.get("giroOk") ~= true then
		mao.primeira = true
		vise.storage.set("giroTeste", true)
	end
	comecaMedida(vise.storage.get("giroSemIk") == true)
end

-- base do braço dobrado: direção do osso e eixo do cotovelo
local function base(dir, n) return { dir, n, vet(dir, n) } end
local function planoDe(polo, u)
	local p = soma(polo, u, -esc(polo, u))
	if tam(p) < 0.02 then p = soma({ 0.55, 0.25, -0.8 }, u, -esc({ 0.55, 0.25, -0.8 }, u)) end
	return unit(p)
end

local function calculaEixos()
	local b0, b1 = mao.l[0], mao.l[4]
	local r1, r2 = vezes(soma(b0.braco, b1.braco), 0.5), vezes(soma(b0.ante, b1.ante), 0.5)
	local l1, l2 = tam(r1), tam(r2)
	if l1 < 0.1 or l2 < 0.1 then return "braço com medidas estranhas" end
	local ang = 2 * sin(TESTE / 2)
	local function delta(i, k) return vezes(soma(mao.l[i][k], soma(vezes(b0[k], 1 - i / 4), b1[k], i / 4), -1), 1 / ang) end
	-- o VISE não documenta o sentido do giro: testamos os dois e fica o que combina com o cotovelo
	local f1, f2, melhor, e1, e2
	for _, inv in ipairs({ false, true }) do
		local d, a, b, r = {}, nil, nil, nil
		for i = 1, 3 do d[i] = vezes(delta(i, "braco"), 1 / l1) end
		a, e1 = eixos(d, unit(r1), inv)
		if not a then return string.format("o ombro não respondeu (%.2f, esperado 2)", e1) end
		for i = 1, 3 do d[i] = vezes(soma(delta(i, "ante"), vet(a[i], r2), inv and 1 or -1), 1 / l2) end
		b, e2, r = eixos(d, unit(r2), inv)
		if b and (not melhor or r < melhor) then f1, f2, melhor, mao.inverso = a, b, r, inv end
	end
	if not f2 then return string.format("o cotovelo não respondeu (%.2f, esperado 2)", e2) end
	local casa = soma(r1, r2)
	local u = unit(casa)
	local polo = planoDe(r1, u)
	local n = vet(polo, u)
	mao.f1, mao.f2, mao.l1, mao.l2, mao.polo = f1, f2, l1, l2, polo
	mao.b1, mao.b2 = base(unit(r1), n), base(unit(r2), n)
	local e, b = b0.esq, b0.bacia
	mao.p = { casa = casa, frente = soma(vezes(e, 0.35), { 0, 0.34, -0.12 }), ombro = soma(e, { -0.02, 0.09, 0.05 }),
		peito = soma(vezes(e, 0.45), { 0, 0.27, -0.20 }), solta = soma(vezes(e, 0.8), { 0, 0.24, -0.06 }),
		fivela = soma(b, { 0.20, 0.13, 0.09 }), clique = soma(b, { 0.20, 0.11, 0.05 }) }
end

local function dobra(alvo, peso)
	local l1, l2 = mao.l1, mao.l2
	local u = unit(alvo)
	local d = clamp(tam(alvo), abs(l1 - l2) + 0.03, (l1 + l2) * 0.995)
	local ca = clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	local p = planoDe(soma(vezes(mao.polo, 1 - peso), { 0.55, 0.25, -0.8 }, peso), u)
	local n = vet(p, u)
	local e = soma(vezes(u, ca), p, math.sqrt(1 - ca * ca))          -- braço
	local a = unit(soma(vezes(u, d), e, -l1))                          -- antebraço
	local g1, g2 = base(e, n), base(a, n)
	local m1, m2 = {}, {}
	for i = 1, 3 do
		m1[i], m2[i] = {}, {}
		for j = 1, 3 do
			m1[i][j] = esc(mao.f1[i], gira(g1, mao.b1, mao.f1[j]))
			m2[i][j] = esc(gira(g1, mao.b1, mao.f2[i]), gira(g2, mao.b2, mao.f2[j]))
		end
	end
	return poeOsso(OSSOS.ombro, quat(m1)) and poeOsso(OSSOS.cotovelo, quat(m2))
end

-- passa pelos pontos sem parar em cada um; para só onde o gesto pede
local function caminho(c, s)
	local i = 1
	while c[i + 2] and c[i + 1][1] <= s do i = i + 1 end
	local a, b = c[i], c[i + 1]
	local h = b[1] - a[1]
	local k = clamp((s - a[1]) / h, 0, 1)
	local function vel(j)
		if c[j][4] then return { 0, 0, 0 } end
		return vezes(soma(mao.p[c[j + 1][2]], mao.p[c[j - 1][2]], -1), h / (c[j + 1][1] - c[j - 1][1]))
	end
	local k2, k3 = k * k, k * k * k
	local r = soma(vezes(mao.p[a[2]], 2 * k3 - 3 * k2 + 1), mao.p[b[2]], 3 * k2 - 2 * k3)
	r = soma(soma(r, vel(i), k3 - 2 * k2 + k), vel(i + 1), k3 - k2)
	return r, a[3] + (b[3] - a[3]) * (3 * k2 - 2 * k3)
end

local function mexeMao(t)
	if not mao then return end
	if mao.n then -- medindo
		local k = mao.n / ESPERA
		mao.n = mao.n + 1
		if k ~= floor(k) then return end
		mao.l[k] = leBraco()
		if not mao.l[k] then semGesto("não consegui ler a posição do braço") return end
		if k < 4 then
			local x, y, z, w = 0, 0, 0, 1
			if k < 3 then
				local q = sin(TESTE / 2)
				x, y, z, w = k == 0 and q or 0, k == 1 and q or 0, k == 2 and q or 0, cos(TESTE / 2)
			end
			if not (poeOsso(OSSOS.ombro, x, y, z, w) and poeOsso(OSSOS.cotovelo, x, y, z, w)) then semGesto("o VISE recusou o giro") end
			return
		end
		local erro = calculaEixos()
		if erro and not mao.semIk then
			registra("volante", "animação do cinto: " .. erro .. "; tentando com o braço solto do volante")
			comecaMedida(true)
			return
		elseif erro then
			semGesto(erro)
			return
		end
		vise.storage.set("giroSemIk", mao.semIk == true)
		mao.n, mao.t0 = nil, t
	end
	local c = mao.prende and PRENDE or SOLTA
	local s = t - mao.t0
	if s >= c.clique and not mao.clicou then
		mao.clicou = true
		poeCinto(mao.prende)
	end
	if s >= c.fim then soltaMao() return end
	-- conferência, com a mão parada no primeiro ponto do gesto
	if mao.prende and s > 0.98 and not mao.conferiu then
		mao.conferiu = true
		local l = leBraco()
		if l then
			local m = soma(l.braco, l.ante)
			local falta, andou = tam(soma(m, mao.p.ombro, -1)), tam(soma(m, mao.p.casa, -1))
			registra("mao", string.format("animação do cinto: a mão andou %d cm e parou a %d cm do alvo%s%s", floor(andou * 100), floor(falta * 100), mao.semIk and " (braço solto do volante)" or "", mao.inverso and " (giro invertido)" or ""))
		end
	end
	if not dobra(caminho(c, s)) then
		local falta = not mao.clicou
		local prende = mao.prende
		soltaMao()
		if falta then poeCinto(prende) end
	end
end

-- ---- trancar -----------------------------------------------------------------------------------
local function paraAlarme()
	if alarmeV and existe(alarmeV) then call("VEHICLE::SET_VEHICLE_ALARM", "h,b->", alarmeV, false) end
	alarmeV = nil
end

local function poeTranca(v, liga, mudo)
	call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", v, liga and 2 or 1)
	trancados[v] = liga or nil
	if not liga and alarmeV == v then paraAlarme() end
	if mudo then return end
	som("tranca.wav")
	avisa(liga and "Carro trancado" or "Carro destrancado", 1.8)
	if not (v == veh and seta) then aceno = { v = v, n = 0, em = 0 } end
end

-- alguém forçando a porta de um carro trancado: alarme
local function vigia(t)
	if alarmeV and t > alarmeAte then paraAlarme() end
	if t < proxVigia then return end
	proxVigia = t + 0.3
	local v = veh or dono
	if not v or not trancados[v] then return end
	if not existe(v) then trancados[v] = nil return end
	local ladrao = false
	if veh then
		local ok, j = call("PED::GET_PEDS_JACKER", "h->h", ped)
		ladrao = ok and existe(j)
	end
	if not ladrao and buffer then
		local x, y, z = lugar(v)
		local saida = buffer.create(16)
		local ok, achou = call("PED::GET_CLOSEST_PED", "v3,f32,b,b,buf,b,b,b,b->b", x or 0, y or 0, z or 0, 5, true, true, saida, false, false, false, false)
		if ok and achou == true then
			local p = buffer.readstring(saida, 0, 16)
			if p ~= ped and existe(p) then
				local okt, tenta = call("PED::IS_PED_TRYING_TO_ENTER_A_LOCKED_VEHICLE", "h->b", p)
				ladrao = okt and tenta == true
			end
		end
	end
	if ladrao and not alarmeV then
		alarmeV, alarmeAte = v, t + 10
		call("VEHICLE::SET_VEHICLE_ALARM", "h,b->", v, true)
		call("VEHICLE::START_VEHICLE_ALARM", "h->", v)
		avisa("Tentaram abrir seu carro! Alarme disparado", 4)
		registra("ladrao", "alarme: alguém tentou abrir o carro trancado")
	end
end

local function pisca(t)
	if not aceno or t < aceno.em then return end
	if aceno.n >= 4 or not existe(aceno.v) or (aceno.v == veh and seta) then
		if existe(aceno.v) and not (aceno.v == veh and seta) then luzes(aceno.v, nil) end
		aceno = nil
		return
	end
	aceno.n, aceno.em = aceno.n + 1, t + 0.17
	luzes(aceno.v, aceno.n % 2 == 1)
end

local function poeFarol(f)
	farol = f
	if veh then
		call("VEHICLE::SET_VEHICLE_LIGHTS", "h,i32->", veh, f == "off" and 1 or 2)
		call("VEHICLE::SET_VEHICLE_FULLBEAM", "h,b->", veh, f == "alta")
	end
end

-- Barco, avião, helicóptero, trem e bicicleta não têm painel de carro. Na dúvida (o jogo não respondeu), é carro.
local tipos = {}
local function tipoDe(v)
	if tipos[v] then return tipos[v] end
	local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", v)
	local tipo = "carro"
	local function eh(nome)
		local okm, x = call("VEHICLE::" .. nome, "u64->b", m)
		return okm and x == true
	end
	if ok and m and not eh("IS_THIS_MODEL_A_CAR") then
		for _, n in ipairs({ "BIKE", "BICYCLE", "BOAT", "HELI", "PLANE", "TRAIN", "JETSKI" }) do
			if eh((n == "JETSKI" and "_" or "") .. "IS_THIS_MODEL_A_" .. n) then tipo = n end -- a bicicleta pode contar como BIKE: vale a última
		end
	end
	tipos = { [v] = tipo } -- só o veículo atual
	if tipo ~= "carro" then vise.log("[painel] veículo do tipo " .. tipo .. (tipo == "BIKE" and ": moto, sem cinto" or ": sem painel")) end
	return tipo
end

local function escolheTema()
	local ok, c = call("VEHICLE::GET_VEHICLE_CLASS", "h->i32", veh)
	M.classe = ok and c or nil
	if ok and CLASSE[c] then return CLASSE[c] end
	local vmax = num("VEHICLE::GET_VEHICLE_ESTIMATED_MAX_SPEED", veh, 0)
	if vmax > 52 then return "esportivo" end
	return "seda"
end

-- carro novo: zera as medições e lê o que der
local function entra(v)
	veh, dono = v, v
	M = { vels = {}, marcha = 1, rpmPico = 0, velAntes = 0, temp = 0.18, setaRumo = 0, setaReto = 0 }
	local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", v)
	modelo = ok and tostring(m) or ""
	seta, farol, neblina = nil, nil, false
	V.vel, V.rpm = 0, 0
	V.tema = escolheTema()
	M.moto = tipoDe(v) == "BIKE" or M.classe == 8
	if M.moto then V.tema = "esportivo" end
	entrou = vise.time.clock()
	poeCinto(O.cintoAuto and not M.moto, true)
	vise.log("[painel] modelo " .. modelo .. " -> " .. V.tema)
end

local function sai()
	ajuste = false
	if seta then poeSeta(nil) end
	soltaMao()
	poeCinto(false, true)
	veh = nil
end

-- ---- teclas ------------------------------------------------------------------------------------
local function apertou(vk)
	local d = vise.input.is_key_down(vk)
	local ok, jp = pcall(vise.input.just_pressed, vk)
	local r = (ok and jp == true) or (d and not antes[vk])
	antes[vk] = d
	return r
end

local function textoAjuste()
	local function s(v) return v and "sim" or "não" end
	return {
		"AJUSTE   setas: mover   , e . : tamanho   P: guardar e sair",
		"T velocidade: " .. (O.mph and "mph" or "km/h") .. "   B cinto automático: " .. s(O.cintoAuto) .. "   Z sons: " .. s(O.sons),
		"M seta desliga sozinha: " .. s(O.setaAuto) .. (ANIMACAO and "   - animação do cinto: " .. s(O.anim) or ""),
	}
end

local function ajusta(p, dt)
	local function eixo(a, b) return (vise.input.is_key_down(b) and 1 or 0) - (vise.input.is_key_down(a) and 1 or 0) end
	O.px = clamp(O.px + eixo(0x25, 0x27) * dt * 0.35, 0, 1)
	O.py = clamp(O.py + eixo(0x26, 0x28) * dt * 0.35, 0, 1)
	O.escala = clamp(O.escala + eixo(KEYS.esq, KEYS.dir) * dt * 0.5, 0.4, 1.6)
	if p.farol then salva("mph", not O.mph) end
	if p.cinto then salva("cintoAuto", not O.cintoAuto) end
	if p.neblina then salva("sons", not O.sons) end
	if p.alerta then salva("setaAuto", not O.setaAuto) end
	if p.tranca and ANIMACAO then salva("anim", not O.anim) end
end

local function celularAberto()
	if vise.gameui and vise.gameui.phone and vise.gameui.phone.is_open then
		local ok, a = pcall(vise.gameui.phone.is_open)
		return ok and a == true
	end
	return false
end

-- fora do carro: chave à distância
local function teclasAPe(f)
	local tecla = apertou(KEYS.tranca)
	if not dono or not (tecla or f) or celularAberto() then return end
	if not existe(dono) then trancados[dono], dono = nil, nil return end
	local x, y, z = lugar(ped)
	local a, b, c = lugar(dono)
	if not x or not a then return end
	local d = math.sqrt((x - a) ^ 2 + (y - b) ^ 2 + (z - c) ^ 2)
	if tecla then
		if d > 25 then avisa("Longe demais do carro", 1.8) else poeTranca(dono, not trancados[dono]) end
	elseif trancados[dono] and d < 6 then
		poeTranca(dono, false) -- o dono indo entrar
	end
end

local function teclas(dt, t)
	local fone = celularAberto()
	local p = {}
	for k, vk in pairs(KEYS) do p[k] = apertou(vk) end
	if fone then return end -- com o celular aberto as teclas são dele
	if p.painel then
		ajuste = not ajuste
		if not ajuste then
			for _, k in ipairs({ "px", "py", "escala" }) do salva(k, O[k]) end
			avisa("Ajuste guardado", 1.6)
		end
		return
	end
	if ajuste then ajusta(p, dt) return end
	if p.esq then poeSeta(seta ~= "E" and "E" or nil) end
	if p.dir then poeSeta(seta ~= "D" and "D" or nil) end
	if p.alerta then poeSeta(seta ~= "A" and "A" or nil) end
	if p.cinto then pedeCinto() end
	if p.tranca then poeTranca(veh, not trancados[veh]) end
	if p.neblina then neblina = not neblina end
	if p.farol then
		poeFarol(farol == "baixa" and "alta" or farol == "alta" and "off" or "baixa")
		avisa(farol == "baixa" and "Farol baixo" or farol == "alta" and "Farol alto" or "Farol desligado", 1.6)
	end
end

-- ---- medições ----------------------------------------------------------------------------------
local RUMOS = { "N", "NO", "O", "SO", "S", "SE", "L", "NE" } -- o rumo do jogo cresce no sentido anti-horário

local function mede(dt, t)
	local mps = num("ENTITY::GET_ENTITY_SPEED", veh, 0)
	local rumo = num("ENTITY::GET_ENTITY_HEADING", veh, 0) -- radianos
	local ok, ligado = call("VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING", "h->b", veh)
	ligado = not ok or ligado == true
	local ant = M.mps or mps
	M.mps = mps

	-- frente / ré
	local okv, vx, vy = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
	local frente = mps
	if okv and type(vx) == "number" and type(vy) == "number" then frente = -sin(rumo) * vx + cos(rumo) * vy end

	-- freada (suavizada) e curva
	local dr = rumo - (M.rumo or rumo)
	if dr > pi then dr = dr - 2 * pi elseif dr < -pi then dr = dr + 2 * pi end
	M.rumo = rumo
	local k = min(1, dt * 7)
	V.gy = V.gy + ((mps - ant) / dt / 9.81 - V.gy) * k

	-- giro: leitura do motor; sem ela, estima pela marcha
	local rpm = num("VEHICLE::GET_VEHICLE_ENVEFF_SCALE", veh, -1)
	if rpm < 0 then
		local topo = M.marcha * 13
		rpm = ligado and 900 + 5600 * clamp((mps - (M.marcha - 1) * 9) / (topo - (M.marcha - 1) * 9), 0, 1) or 0
		if mps > topo * 0.97 and M.marcha < 6 then M.marcha = M.marcha + 1 elseif mps < (M.marcha - 1) * 11 then M.marcha = M.marcha - 1 end
	else
		-- subiu marcha: giro cai com a velocidade mantida; desceu: giro sobe sem ganhar velocidade
		M.lento = (M.lento or rpm) + (rpm - (M.lento or rpm)) * min(1, dt * 5)
		if mps < 1.5 then
			M.marcha = 1
		elseif t > (M.trocaAt or 0) + 0.45 then
			if rpm < M.lento * 0.84 and mps > ant - 3 * dt and mps > 4 then
				M.marcha, M.trocaAt = min(8, M.marcha + 1), t
			elseif rpm > M.lento * 1.2 and mps < ant and M.marcha > 1 then
				M.marcha, M.trocaAt = M.marcha - 1, t
			end
			M.marcha = min(M.marcha, 1 + floor(mps / 4)) -- devagar demais para marcha alta
		end
	end
	if not ligado then rpm = 0 end
	V.marcha = not ligado and "P" or frente < -0.7 and "R" or mps < 0.4 and "N" or tostring(floor(M.marcha))

	-- saúde (0..1 no VI)
	local eng = clamp(num("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", veh, 1), 0, 1)
	V.lataria = clamp(num("VEHICLE::GET_VEHICLE_BODY_HEALTH", veh, 1), 0, 1)

	-- batida: perdeu mais de ~40 km/h em 0,2 s (freada nenhuma faz isso)
	local vs = M.vels
	vs[#vs + 1] = { t, mps }
	while vs[1][1] < t - 0.2 do table.remove(vs, 1) end
	local pico = 0
	for i = 1, #vs do pico = max(pico, vs[i][2]) end
	M.pico = pico
	if pico - mps > 11 and t > (M.batidaAt or 0) + 2 then
		M.batidaAt, M.engAntes = t, V.saude
		M.batida = pico * 3.6
	end
	if M.batida and t > M.batidaAt + 0.5 then
		local perdeu = floor(max(0, M.engAntes - eng) * 100 + 0.5)
		avisa((M.moto and "Batida!" or cinto and "Batida: o cinto segurou você" or "Batida sem cinto!") .. (perdeu > 0 and string.format("  |  motor -%d%%", perdeu) or ""), 4)
		M.batida = nil
	end
	V.saude = eng

	-- combustível: o tanque do próprio jogo (capacidade e nível)
	local rn = clamp(rpm / 7000, 0, 1)
	if t > (M.tanqueEm or 0) and buffer then
		M.tanqueEm = t + 0.25
		local a, b = buffer.create(16), buffer.create(16)
		if call("VEHICLE::_GET_VEHICLE_PETROL_CAPACITY_AND_LEVEL", "h,buf,buf->", veh, a, b) then
			local cap, nivel = buffer.readf32(a, 0), buffer.readf32(b, 0)
			M.temTanque = cap == cap and nivel == nivel and cap > 0.01 and cap < 100000
			V.comb = M.temTanque and clamp(nivel / cap, 0, 1) or 0
			if not M.contouTanque then
				M.contouTanque = true
				vise.log(string.format("[painel] tanque do jogo: %.2f de %.2f", nivel, cap))
			end
		end
	end
	local c = V.comb

	-- temperatura: 0,5 = normal; motor danificado e giro alto esquentam
	local alvo = ligado and 0.42 + 0.12 * rn + 0.6 * (1 - eng) or 0.1
	M.temp = M.temp + (alvo - M.temp) * min(1, dt / (alvo > M.temp and 22 or 60))
	V.temp = clamp(M.temp, 0, 1)

	V.odo = V.odo + mps * dt / 1000
	local graus = (-rumo * 180 / pi) % 360
	V.rumo = string.format("%s  %03d°", RUMOS[floor((rumo * 180 / pi % 360 + 22.5) / 45) % 8 + 1], floor(graus + 0.5) % 360)

	-- ponteiros com inércia; varredura completa ao ligar
	local kk = min(1, dt * 14)
	V.vel = V.vel + (mps * 3.6 - V.vel) * min(1, dt * 18)
	if mps < 0.15 then V.vel = 0 end
	V.rpm = V.rpm + (rpm / 1000 - V.rpm) * kk

	-- seta desliga sozinha depois da curva
	if O.setaAuto and (seta == "E" or seta == "D") then
		M.setaRumo = M.setaRumo + (seta == "E" and dr or -dr)
		if M.setaRumo > 0.7 then M.setaVirou = true end
		M.setaReto = (abs(dr / dt) < 0.08) and M.setaReto + dt or 0
		if M.setaVirou and M.setaReto > 0.35 then poeSeta(nil) end
	end

	-- luzes do painel
	local f = floor(t / 0.36) % 2 == 0
	if seta and f ~= fase then som(f and "tique.wav" or "taque.wav") end
	fase = f
	if seta == "A" then
		if M.alertaF ~= f then
			if M.alertaF == true then
				local okE, e = call("VEHICLE::_GET_LIGHTS_STATE", "h,u32->b", veh, GRUPOS[1])
				local okD, d = call("VEHICLE::_GET_LIGHTS_STATE", "h,u32->b", veh, GRUPOS[2])
				if okE and okD then registra("alerta", "pisca-alerta: luz esquerda " .. tostring(e) .. ", direita " .. tostring(d)) end
			end
			M.alertaF = f
			luzes(veh, f)
		end
	end
	L.setaE, L.setaD = f and (seta == "E" or seta == "A"), f and (seta == "D" or seta == "A")
	L.baixa, L.alta, L.neblina = farol == "baixa" or farol == "alta", farol == "alta", neblina
	L.cinto = not M.moto and not cinto and (mps < 4 or f)
	L.motor = eng < 0.6 and (eng > 0.25 or f)
	L.comb = M.temTanque and c < 0.15 and (c > 0.05 or f)
	L.temp = V.temp > 0.8
	L.tranca = trancados[veh] == true
	L.abs = V.gy < -0.85 and mps > 5 and floor(t * 9) % 2 == 0
	local okh, fm = call("VEHICLE::_IS_VEHICLE_HANDBRAKE_ON", "h->b", veh)
	L.freio = okh and fm == true

	if not M.moto and not cinto and mps > 6 and t > proxAviso then
		proxAviso = t + 6
		som("aviso.wav")
	end
	if t > proxCinto then -- outros mods e a troca de personagem mexem nesta opção
		proxCinto = t + 0.5
		call("PED::SET_PED_CONFIG_FLAG", "h,i32,b->", ped, 6, cinto)
	end
end

-- ---- cinto de verdade --------------------------------------------------------------------------
-- Preso: o comando de sair do carro fica bloqueado e parte do dano da batida volta para o personagem.
-- (O jogo não oferece um "dano de batida" separado: medimos a vida perdida junto da freada brusca. Tiro não conta.)
local function seguraCinto(t, f)
	if f and not cinto and trancados[veh] then poeTranca(veh, false) end -- por dentro a porta sempre abre
	if cinto then
		call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, INPUT_VEH_EXIT, false)
		if f then avisa("Solte o cinto (B) para sair do carro", 2) end
	end
	-- impacto: perdeu mais de ~13 km/h em 0,2 s (nem freada forte chega nisso)
	local queda = (M.pico or 0) - (M.mps or 0)
	if queda > 3.5 then
		if t > (M.impactoAt or -9) + 0.8 then M.impacto = 0 end
		M.impactoAt, M.impacto = t, max(M.impacto or 0, queda)
	end
	local ok, vida = call("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped)
	if not ok or type(vida) ~= "number" then return end
	if M.vida and vida < M.vida then
		M.perda, M.perdaAt = (M.perda or 0) + M.vida - vida, t
	end
	M.vida = vida
	if not M.perda then return end
	if t < (M.impactoAt or -9) + 0.8 then
		local perda = M.perda
		M.perda = nil
		local okm, morto = call("ENTITY::IS_ENTITY_DEAD", "h->b", ped)
		if not cinto or vida <= 0 or not okm or morto == true then return end
		local volta = floor(perda * (M.impacto < 11 and 0.75 or 0.35) + 0.5) -- batida leve: -75% de dano; forte: -35%
		if volta < 1 then return end
		if call("ENTITY::SET_ENTITY_HEALTH", "h,i32,u64,u64,b,b->", ped, vida + volta, "0x0000000000000000", "0x0000000000000000", false, false) then
			M.vida = vida + volta
			registra("dano", string.format("cinto: batida de %d km/h, vida %d -> %d, devolvido %d", floor(M.impacto * 3.6 + 0.5), vida + perda, vida, volta))
			if M.impacto < 11 then avisa(string.format("O cinto reduziu o impacto (-%d%% de dano)", floor(volta / perda * 100 + 0.5)), 2) end
		end
	elseif t > M.perdaAt + 0.3 then
		M.perda = nil -- não foi batida
	end
end

-- lê o jogo; false = jogo pausado (nada na tela)
local function passo(dt, t)
	visivel = false
	-- jogo pausado: o relógio dele para
	local okt, ms = call("MISC::GET_GAME_TIMER", "->i32")
	if okt and ms ~= jogoMs then jogoMs, jogoAt = ms, t end
	if okt and t - jogoAt > 0.3 then return false end

	local ok, p = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or not N.handle_valid(p) then return true end
	local v = nil
	local okv, x = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", p, false)
	if okv and N.handle_valid(x) then
		local oke, existe = call("ENTITY::DOES_ENTITY_EXIST", "h->b", x)
		if oke and existe == true then
			local tipo = tipoDe(x)
			if tipo == "carro" or tipo == "BIKE" then v = x end
		end
	end
	if veh and (v ~= veh or p ~= ped) then
		if cinto and p == ped then registra("saiu", string.format("saiu do carro com o cinto preso (%d km/h, última batida há %.1f s)", floor((M.mps or 0) * 3.6 + 0.5), t - (M.impactoAt or 0))) end
		sai()
	end
	ped = p
	local f = apertou(SAIR)
	pisca(t)
	vigia(t)
	if not v then teclasAPe(f) return true end
	if not veh then entra(v) end
	mede(dt, t)
	teclas(dt, t)
	mexeMao(t)
	seguraCinto(t, f)
	local okf, escuro = call("CAMERA::IS_SCREEN_FADED_OUT", "->b")
	visivel = O.ligado and not (okf and escuro == true)
	return true
end

-- ---- desenho -----------------------------------------------------------------------------------
-- Usa a chamada de imagem do próprio jogo, dentro do quadro. A camada do VISE (vise.ui.on_hud) não serve:
-- com geração de quadros ligada (DLSS/FSR/XeSS) o VISE a desliga e nada aparece.
-- Coordenadas da tela: 1080 de altura, largura conforme a proporção.
local NS = "0x9F47B86CD5A28148" -- GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV
local MAX_SPRITES = 330         -- a lista do jogo aguenta 400 por quadro, somando todos os mods
local chaves = {}               -- página do atlas -> { chave, nome em hash }
local tentaEm, falhas, nSprites = {}, 0, 0
local LT = 1920                 -- largura da tela em unidades
local X0, Y0, E, A = 0, 0, 1, 1 -- origem, escala e transparência do quadro

local function pagina(p, t)
	if chaves[p] then return true end
	if t < (tentaEm[p] or 0) then return false end
	tentaEm[p] = t + 1
	local g = vise.gameui
	if type(g) ~= "table" or type(g.picture_load) ~= "function" then
		registra("imagens", "vise.gameui.picture_load não existe nesta versão do VISE")
		return false
	end
	local nome = "painel_carro_" .. p
	local ok, chave, motivo = pcall(g.picture_load, DIR .. "atlas_" .. p .. ".png", nome)
	if not ok or type(chave) ~= "string" then
		registra("img" .. p, "imagem " .. p .. " não carregou ainda: " .. tostring(ok and motivo or chave))
		return false
	end
	chaves[p] = { chave, vise.joaat(nome) }
	vise.log("[painel] imagem " .. p .. " carregada: " .. chave)
	return true
end

-- um pedaço do atlas, pelo centro; giro em radianos, já no sentido do jogo (ver linha)
local function sprite(p, u1, v1, u2, v2, cx, cy, w, h, giro, r, g, b, a)
	a = a * A
	if a <= 0.004 or nSprites >= MAX_SPRITES then return end
	nSprites = nSprites + 1
	local k, tam = chaves[p], PAGINAS[p]
	local ok, erro = pcall(N.call, NS, "u64,u32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->", k[1], k[2],
		(X0 + cx * E) / LT, (Y0 + cy * E) / 1080, w * E / LT, h * E / 1080, giro,
		floor(clamp(r, 0, 1) * 255 + 0.5), floor(clamp(g, 0, 1) * 255 + 0.5), floor(clamp(b, 0, 1) * 255 + 0.5), floor(clamp(a, 0, 1) * 255 + 0.5),
		u1 / tam[1], v1 / tam[2], u2 / tam[1], v2 / tam[2])
	if not ok then
		falhas = falhas + 1
		registra("sprite", "o jogo recusou o desenho: " .. tostring(erro))
	end
end

local function corSaude(v)
	if v > 0.6 then return 0.27, 0.94, 0.54 elseif v > 0.3 then return 1, 0.69, 0.18 end
	return 1, 0.23, 0.2
end

-- O jogo gira a imagem no sentido anti-horário e nas medidas 0..1 da tela, sem corrigir a proporção:
-- uma peça girada sai torta e no ângulo errado. Aqui escolhemos o giro, o comprimento e a largura que,
-- depois dessa deformação, dão exatamente a linha pedida.
local function linha(x1, y1, x2, y2, r, g, b, a, w, nome)
	local q = REG[nome or "traco"]
	local dx, dy = x2 - x1, y2 - y1
	local c = math.sqrt(dx * dx + dy * dy)
	if c < 0.01 then return end
	local prop = LT / 1080
	local giro = math.atan2(dy * prop, dx)
	local enc = math.sqrt(cos(giro) ^ 2 + (sin(giro) / prop) ^ 2)
	sprite(q[1], q[2] + 2, q[3], q[2] + q[4] - 2, q[3] + q[5], (x1 + x2) / 2, (y1 + y2) / 2, c / enc, w * 2 * enc, -giro, r, g, b, a)
end

local function pedaco(nome, x, y, w, h, r, g, b, a, m)
	local q = REG[nome]
	m = m or 0
	sprite(q[1], q[2] + m, q[3] + m, q[2] + q[4] - m, q[3] + q[5] - m, x + w / 2, y + h / 2, w, h, 0, r, g, b, a)
end

local function caixa(x, y, w, h, r, g, b, a, raio)
	if raio < h / 2 - 0.01 then
		pedaco("branco", x, y, w, h, r, g, b, a, 3)
	elseif w <= h + 0.01 then
		pedaco("disco", x, y, w, h, r, g, b, a)
	else -- pílula: duas metades de disco e o miolo
		local q, k = REG.disco, h / 2
		local mx = q[2] + q[4] / 2
		sprite(q[1], q[2], q[3], mx, q[3] + q[5], x + k / 2, y + k, k, h, 0, r, g, b, a)
		sprite(q[1], mx, q[3], q[2] + q[4], q[3] + q[5], x + w - k / 2, y + k, k, h, 0, r, g, b, a)
		pedaco("branco", x + k, y + h / 32, w - h, h - h / 16, r, g, b, a, 3)
	end
end

local imagem = pedaco

-- texto -> lista de códigos (o Luau do jogo não tem utf8.codepoint garantido)
local function codigos(s)
	local o, i = {}, 1
	while i <= #s do
		local c, n = string.byte(s, i), 0
		if c >= 0xF0 then c, n = c - 0xF0, 3 elseif c >= 0xE0 then c, n = c - 0xE0, 2 elseif c >= 0xC0 then c, n = c - 0xC0, 1 end
		for k = 1, n do c = c * 64 + ((string.byte(s, i + k) or 0x80) - 0x80) end
		o[#o + 1] = c
		i = i + 1 + n
	end
	return o
end

local function largura(cs, f, ate)
	local w = 0
	for i = 1, ate or #cs do
		local g = f.g[cs[i]] or (cs[i] ~= 32 and f.g[63])
		w = w + (g and g[4] or f.espaco)
	end
	return w
end

local function medeTexto(s, tam)
	return largura(codigos(s), FONTES[20]) * tam / 20
end

-- escreve centrado em y; corta com reticências quando passa de larg
local function escreve(s, x, y, tam, r, g, b, al, larg)
	local cs = codigos(s)
	local corpo = 20
	if tam * E > 24 then
		corpo = 44
		for i = 1, #cs do if not FONTES[44].g[cs[i]] then corpo = 20 end end
	end
	local f = FONTES[corpo]
	local k = tam / corpo
	local w = largura(cs, f) * k
	if larg and larg > 0 and w > larg then
		local n = #cs
		local fim = f.g[0x2026][4]
		while n > 1 and (largura(cs, f, n) + fim) * k > larg do n = n - 1 end
		for i = #cs, n + 1, -1 do cs[i] = nil end
		cs[n + 1] = 0x2026
		w = largura(cs, f) * k
	end
	local px = x - (al == "c" and w / 2 or al == "d" and w or 0)
	for i = 1, #cs do
		local q = f.g[cs[i]] or (cs[i] ~= 32 and f.g[63])
		if q then
			sprite("base", q[1], q[2], q[1] + q[3], q[2] + f.h, px + (q[3] / 2 - 2) * k, y, q[3] * k, f.h * k, 0, r, g, b, 1)
			px = px + q[4] * k
		else
			px = px + f.espaco * k
		end
	end
end

local function ponto(cx, cy, r, g)
	local a = (g - 90) * pi / 180
	return cx + r * cos(a), cy + r * sin(a)
end

local D = {}

function D.ponteiro(i, v)
	local mx = O.mph and i.maxm or i.maxk
	local x = v[i.v]
	if i.v == "vel" and O.mph then x = x * MPH end
	local g = i.a0 + (i.a1 - i.a0) * clamp(max(x / mx, v.varre), 0, 1.02)
	local x1, y1 = ponto(i.cx, i.cy, i.r0, g)
	local x2, y2 = ponto(i.cx, i.cy, i.r1, g)
	local xm, ym = ponto(i.cx, i.cy, i.r0 + (i.r1 - i.r0) * 0.72, g)
	local c = i.cor
	linha(x1, y1, x2, y2, c[1], c[2], c[3], 0.38, i.w * 2.2, "halo")
	linha(x1, y1, xm, ym, c[1], c[2], c[3], 1, i.w)
	linha(xm, ym, x2, y2, c[1], c[2], c[3], 1, i.w * 0.6)
	if i.cubo > 0 then
		local q, k = i.cubo, i.cuboCor
		caixa(i.cx - q, i.cy - q, q * 2, q * 2, k[1], k[2], k[3], 1, q)
		caixa(i.cx - q * 0.45, i.cy - q * 0.45, q * 0.9, q * 0.9, k[1] + 0.12, k[2] + 0.12, k[3] + 0.12, 1, q * 0.45)
	end
end

function D.icone(i)
	local c = i.cor
	if L[i.id] then
		imagem("i_" .. i.id, i.x - 2, i.y - 2, i.s + 4, i.s + 4, c[1], c[2], c[3], 0.28)
		imagem("i_" .. i.id, i.x, i.y, i.s, i.s, c[1], c[2], c[3], 1)
	else
		imagem("i_" .. i.id, i.x, i.y, i.s, i.s, 0.62, 0.66, 0.68, 0.2)
	end
end

-- cadeado: fechado e aceso = trancado; aberto e apagado = destrancado
function D.cadeado(i)
	local c = i.cor
	if L.tranca then
		imagem("i_trancado", i.x - 2, i.y - 2, i.s + 4, i.s + 4, c[1], c[2], c[3], 0.28)
		imagem("i_trancado", i.x, i.y, i.s, i.s, c[1], c[2], c[3], 1)
	else
		imagem("i_aberto", i.x, i.y, i.s, i.s, 0.8, 0.84, 0.86, 0.5)
	end
end

function D.digitos(i, v)
	local n = floor((O.mph and v.vel * MPH or v.vel) + 0.5)
	n = clamp(n, 0, 999)
	local c = i.cor
	local div, aceso = 100, false
	for k = 0, i.n - 1 do
		local d = floor(n / div) % 10
		aceso = aceso or d > 0 or k == i.n - 1
		imagem(i.set .. string.format("%d", d), i.x + k * i.passo, i.y, i.w, i.h, c[1], c[2], c[3], aceso and 1 or i.apagado)
		div = div / 10
	end
end

function D.texto(i, v)
	local s, c = nil, i.cor
	if i.v == "marcha" then s = v.marcha
	elseif i.v == "motorPct" then s = string.format("%d%%", floor(v.saude * 100 + 0.5))
	elseif i.v == "rumo" then s = v.rumo
	elseif i.v == "odo" then
		local n = floor((O.mph and v.odo * MPH or v.odo) * 10) % 1000000
		for k = 5, 0, -1 do
			escreve(string.format("%d", n % 10), i.x - 38.3 + k * 15.33, i.y, i.tam, c[1], c[2], c[3], "c")
			n = floor(n / 10)
		end
		return
	end
	if c == "saude" then
		local r, g, b = corSaude(v.saude)
		if v.claro then r, g, b = r * 0.95, g * 0.95, b * 0.95 end
		escreve(s, i.x, i.y, i.tam, r, g, b, i.al)
	else
		escreve(s, i.x, i.y, i.tam, c[1], c[2], c[3], i.al)
	end
end

function D.leds(i, v)
	local f = v.rpm / LAYOUT[v.tema].rpmmax
	local n = #i.pontos
	local corta = f > i.ate and floor(v.t * 14) % 2 == 0 -- no limite, tudo pisca
	for k = 1, n do
		local p = i.pontos[k]
		local on = f > i.de + (i.ate - i.de) * (k - 1) / n and not corta
		local r, g, b = 0.27, 0.94, 0.54
		if k > n * 0.75 then r, g, b = 1, 0.23, 0.25 elseif k > n * 0.45 then r, g, b = 1, 0.69, 0.18 end
		if on then caixa(p[1] - i.r * 1.9, p[2] - i.r * 1.9, i.r * 3.8, i.r * 3.8, r, g, b, 0.22, i.r * 1.9) end
		caixa(p[1] - i.r, p[2] - i.r, i.r * 2, i.r * 2, on and r or 0.3, on and g or 0.32, on and b or 0.33, on and 1 or 0.55, i.r)
	end
end

function D.motor(i, v)
	local r, g, b = corSaude(v.saude)
	local a = 1
	if v.saude < 0.25 then a = 0.55 + 0.45 * sin(v.t * 9) end
	imagem("motorao", i.x, i.y, i.w, i.h, r, g, b, a)
end

local function corBarra(modo, v)
	if modo == "saude" then return corSaude(v) end
	if modo == "comb" then
		if v < 0.15 then return 1, 0.23, 0.2 elseif v < 0.3 then return 1, 0.69, 0.18 end
		return 0.85, 0.95, 0.9
	end
	if v > 0.8 then return 1, 0.23, 0.2 elseif v > 0.66 then return 1, 0.69, 0.18 elseif v < 0.3 then return 0.31, 0.62, 1 end
	return 0.85, 0.95, 0.9
end

function D.barra(i, v)
	local x = v[i.v]
	local r, g, b = corBarra(i.modo, x)
	local p = i.w / i.n
	for k = 0, i.n - 1 do
		local on = x * i.n > k + 0.02
		caixa(i.x + k * p, i.y, p - 2, i.h, on and r or 0.5, on and g or 0.5, on and b or 0.5, on and 1 or 0.22, 1)
	end
end

function D.musica(i, v)
	if v.musica == "" then return end
	local c = i.cor
	imagem("i_nota", i.x, i.y - i.s / 2, i.s, i.s, 1, 0.31, 0.58, 1)
	escreve(v.musica, i.x + i.s + 5, i.y, i.tam, c[1], c[2], c[3], "e", i.larg)
end

local quadroVisto, telaEm = -1, 0
local nDesenhos, nPerdidos = 0, 0 -- quadros desenhados e quadros do jogo sem tick (piscam)
local function tela(t)
	if t < telaEm or not buffer then return end
	telaEm = t + 5
	local w, h = buffer.create(4), buffer.create(4)
	if pcall(N.call, "0xB7AE79EB148BBA50", "buf,buf->", w, h) then -- GRAPHICS::GET_ACTUAL_SCREEN_RESOLUTION
		local a, b = buffer.readi32(w, 0), buffer.readi32(h, 0)
		if a >= 320 and b >= 200 and a <= 16384 and b <= 16384 then LT = 1080 * a / b end
	end
end

local function desenha(dt, t)
	alfa = clamp(alfa + (visivel and dt or -dt) * 4, 0, 1)
	local soAviso = alfa <= 0 and not veh and O.ligado and t < avisoAte -- a pé só aparecem os avisos
	if (alfa <= 0 and not soAviso) or falhas > 50 then return end
	-- as imagens valem um quadro: dois ticks no mesmo quadro desenhariam em dobro
	local okq, q = pcall(N.call, "0x030EFF3E882056A7", "->i32") -- MISC::GET_FRAME_COUNT
	if okq then
		if q == quadroVisto then return end
		if quadroVisto >= 0 and nDesenhos > 0 and q > quadroVisto and q < quadroVisto + 30 then nPerdidos = nPerdidos + q - quadroVisto - 1 end
		quadroVisto = q
	end
	tela(t)
	local tema = V.tema
	if not pagina("base", t) or not pagina(tema, t) then return end
	local lay = LAYOUT[tema]
	nSprites = 0
	E, A = O.escala, alfa
	X0, Y0 = (LT - lay.w * E) * O.px, (1080 - lay.h * E) * O.py
	V.t = t
	local s = (t - entrou) / 1.1 -- varredura: sobe e desce uma vez ao ligar
	V.varre = s < 1 and sin(clamp(s, 0, 1) * pi) or 0
	if not soAviso then
		imagem(tema .. (O.mph and "_m" or "_k"), 0, 0, lay.w, lay.h, 1, 1, 1, 1)
		for _, i in ipairs(lay.itens) do D[i.k](i, V) end
	end
	nDesenhos = nDesenhos + 1
	if nDesenhos == 1 or nDesenhos == 600 then
		registra("quadros" .. nDesenhos, string.format("desenho %d: painel %s, %d imagens, %d recusadas, largura %d, %d quadros sem tick",
			nDesenhos, tema, nSprites, falhas, LT, nPerdidos))
	end
	local linhas = ajuste and textoAjuste() or t < avisoAte and { aviso } or {}
	-- acima do painel; se ele estiver no alto da tela, embaixo
	local y0 = Y0 > #linhas * 34 * E + 12 and -6 - #linhas * 34 or lay.h + 6
	if soAviso then y0 = lay.h - 34 end
	for k, s2 in ipairs(linhas) do
		local w = medeTexto(s2, 15) + 28
		local x = clamp(lay.w / 2 - w / 2, 8 / E - X0 / E, max(8 / E - X0 / E, (LT - 8 - X0) / E - w))
		A = ajuste and 1 or (soAviso and 1 or alfa) * clamp((avisoAte - t) / 0.3, 0, 1)
		caixa(x, y0 + (k - 1) * 34, w, 30, 0.03, 0.035, 0.045, 0.88, 15)
		escreve(s2, x + w / 2, y0 + (k - 1) * 34 + 15, 15, 1, 1, 1, "c")
	end
end

vise.on_tick(function(dt)
	local t = vise.time.clock()
	if not (dt > 0) or dt > 0.25 then dt = 1 / 30 end
	if not N.available() then alfa = 0 return end
	local andando = passo(dt, t)
	if not andando then alfa = 0 return end
	local certo, erro = pcall(desenha, dt, t)
	if not certo then registra("desenho", "erro no desenho: " .. tostring(erro)) end
end)

local ui = vise.ui
-- ---- menu (só aparece quando o VISE consegue desenhar a camada dele) --------------------------------------------------------------------------------------
ui.on_menu(function()
	ui.window("Painel do Carro", function()
		local function marca(rotulo, k)
			local v, mudou = ui.checkbox(rotulo, O[k])
			if mudou then salva(k, v) end
		end
		local function desliza(rotulo, k, a, b)
			local v, mudou = ui.slider_float(rotulo, O[k], a, b)
			if mudou then salva(k, v) end
		end
		marca("Mostrar painel", "ligado")
		marca("Milhas (mph)", "mph")
		if veh then ui.text("Painel deste carro: " .. NOMES[V.tema]) end
		ui.separator()
		desliza("Tamanho", "escala", 0.4, 1.6)
		desliza("Posição horizontal", "px", 0, 1)
		desliza("Posição vertical", "py", 0, 1)
		ui.separator()
		marca("Sons (seta, cinto)", "sons")
		marca("Afivelar o cinto ao entrar", "cintoAuto")
		marca("Seta desliga depois da curva", "setaAuto")
		if ANIMACAO then marca("Animação de colocar o cinto", "anim") end
		ui.separator()
		ui.text(", e . setas  |  M alerta  |  B cinto  |  T farol")
		ui.text("Z neblina  |  - trancar  |  P ajuste na tela")
	end, { x = 60, y = 60, w = 470, h = 430 })
end)

vise.on_unload(function()
	if veh then pcall(sai) end
	if aceno then pcall(luzes, aceno.v, nil) end
	pcall(paraAlarme)
	for v in pairs(trancados) do
		if existe(v) then call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", v, 1) end
	end
	for _, k in pairs(chaves) do pcall(vise.gameui.picture_release, k[1]) end
end)

vise.timer.after(1800, function() vise.events.emit("tocai.np_req", true) end)
vise.log("[painel] painel do carro pronto")
