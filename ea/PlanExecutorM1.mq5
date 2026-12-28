//+------------------------------------------------------------------+
//|                                            PlanExecutorM1.mq5    |
//|  PlanExecutorM1 = PlanExecutor v1.60 dont les zones de REBOND se  |
//|    confirment en M1, avec les filtres validés par l'observateur   |
//|    M1 (27 nov. - 16 déc. 2026 : rebonds M1 +12,2R sur 25 signaux,  |
//|    rebonds M5 +1,7R sur 23) : mèche de rejet M1 dans la zone,     |
//|    bougie M5 en cours dans le sens du trade, spread maximum en %  |
//|    de la bougie de signal. Les CASSURES restent confirmées en M5  |
//|    (cassures M1 : -3,7R sur 8). Tout le reste est identique à la  |
//|    v1.60 : feu vert, feu vert anticipé, verrou, suivi, coup du    |
//|    mois, ordres de Claude, xm.csv. Fichier séparé de             |
//|    PlanExecutor.mq5 (M5), qui reste sur le compte démo.           |
//|  PlanExecutorM1 1.60-M1 : première version.                       |
//|  PlanExecutorM1 1.61-M1 (28 déc. 2026) :                          |
//|    (1) RebondDirect : une zone de rebond entre dès que le prix    |
//|    touche son bord, avec le stop du plan, sans attendre la preuve |
//|    M1 ; le feu vert est demandé quand le prix approche. Le coup   |
//|    du mois garde sa preuve M1, les cassures leur preuve M5 ;      |
//|    (2) sortie propre aux rebonds : verrou RebLockTriggerR /       |
//|    RebLockKeepR et suivi à partir de RebTrailStartR. Les cassures |
//|    gardent LockTriggerR / LockKeepR / TrailStartR.                |
//|    Rejeu du 12 oct. au 24 déc. : 163 rebonds, +46R (+0,28R par    |
//|    trade), contre +5R avec le verrou 0,5R/0,25R.                  |
//|  Exécute le « Plan de trading du jour » publié chaque matin      |
//|  sur GitHub : zones journalières + confirmation SMC en M15.       |
//|                                                                  |
//|  Format attendu du fichier plan.csv (séparateur ;) :             |
//|    #date;2026-10-12                 date du plan (heure Cayenne)  |
//|    #news;2026-10-14 09:30           annonce, heure de Cayenne     |
//|    SYMBOLE;SENS;ZONE_BAS;ZONE_HAUT;SL_JOUR;TP;TP1                 |
//|    GOLD#;SELL;4205;4219;4255;4115;4150                            |
//|    8e colonne facultative COUP = coup du mois (v1.45)            |
//|    ou CASSURE = entrée sur cassure d'un niveau (v1.51)           |
//|    ou CASSURE COUP = cassure qui devient le coup du mois (v1.60) |
//|  v1.60 : seule une ligne « CASSURE COUP » devient le coup ; une  |
//|    ligne CASSURE simple sur le marché du coup reste une cassure  |
//|    normale (risque habituel), le plan peut donc toujours en     |
//|    poser une sur le marché du coup                               |
//|  v1.59 : (1) la ligne CASSURE du marché du coup devient le coup  |
//|    si elle entre la première (CoupBreakout), au lieu d'annuler   |
//|    le coup ; (2) un marché qui ne peut pas viser MinGainMoney    |
//|    avec la marge du compte ne prend pas de place prioritaire     |
//|    (PriorityNeedsGain) ; (3) zone de rebond touchée dès que le   |
//|    prix arrive à ZoneNearATR × ATR D1 de son bord               |
//|  v1.58 : PriorityZones compte les MARCHÉS, pas les lignes : le   |
//|    rebond et la cassure d'un marché partagent une place, et un   |
//|    marché dont toutes les zones sont refusées laisse sa place    |
//|  v1.57 : indices US (IndexSymbols) : aucune entrée ni feu vert   |
//|    anticipé avant l'ouverture de Wall Street (IndexOpenNY, heure |
//|    de New York, été/hiver calculés) ; l'état des zones (demandes |
//|    de feu vert, sommet, entrée du jour) est gardé dans un fichier|
//|    et retrouvé si l'EA redémarre ; feu vert anticipé redemandé  |
//|    tant que le prix est dans la zone (s'il était bloqué avant)   |
//|  v1.56 : feu vert anticipé -> l'EA demande le GO dès que le prix |
//|    touche la zone (ou approche du niveau d'une cassure) ; GO =   |
//|    entrée à la seconde du signal pendant ArmValidMin minutes    |
//|    (ratio, lot, gain minimum toujours vérifiés au signal)       |
//|  v1.55 : verrou du gain en fois le risque du trade (LockTriggerR,|
//|    LockKeepR) : il s'adapte à chaque trade et au solde ; version |
//|    et réglages clés écrits dans xm.csv (champs version=,        |
//|    reglages=) ; chiffres du calcul dans le refus « lot minimum » |
//|    et zone gardée si la valeur du tick est illisible            |
//|  v1.54 : la preuve M5 d'une entrée sur rebond est plafonnée à     |
//|    ConfirmMaxATR × ATR D1 du sommet (après une montée verticale,  |
//|    l'EA n'attend plus le pied du saut) ; volumes à 3 décimales     |
//|    quand le pas de volume est < 0,01 (ex. 0.001 lot)              |
//|  v1.53 : chaque réveil de Claude commence par [RÉEL] ou [DÉMO],  |
//|    le numéro du compte, la branche des données et le fichier     |
//|    d'ordres (le même Claude suit les deux comptes)               |
//|  v1.52 : gain verrouillé -> si le stop idéal est trop près du    |
//|    prix pour XM (niveau des stops), le SL est posé au plus près   |
//|    autorisé tant qu'il garantit un gain ; échec écrit dans xm.csv |
//|    (champ verrou= : réglage chargé + dernier verrouillage),       |
//|    niveau des stops ajouté aux lignes QUOTE                       |
//|  v1.51 : zones CASSURE -> vente : ZONE_HAUT = niveau à casser,    |
//|    ZONE_BAS = prix le plus bas accepté ; entrée à la première     |
//|    clôture M5 entre les deux (achat : l'inverse). Une seule       |
//|    entrée par marché et par jour : l'autre zone est annulée.      |
//|  v1.50 : FastMoveAlert -> réveil immédiat si le prix part contre |
//|    une position de plus de FastMoveATR × ATR D1 en 15 minutes     |
//|  v1.49 : ConfirmEntries -> avant chaque entrée, l'EA réveille   |
//|    Claude et attend GO ou NON dans actions.csv                   |
//|  v1.48 : DayFilter -> pas de vente si le marché est au-dessus   |
//|    de son ouverture du jour, pas d'achat s'il est en dessous      |
//|  v1.47 : PriorityZones = N -> seules les N premières zones du   |
//|    plan entrent, les suivantes attendent en réserve              |
//|                                                                  |
//|  À autoriser dans Outils > Options > Expert Advisors > WebRequest |
//|    https://raw.githubusercontent.com                             |
//|    https://api.github.com          (envoi des données XM)        |
//|                                                                  |
//|  v1.10 : envoie toutes les 15 min les cours XM, le compte, les   |
//|  positions et les trades dans xm.csv (branche « live » du dépôt). |
//+------------------------------------------------------------------+
#property copyright "Plan de trading du jour"
#property version   "1.61"

#include <Trade\Trade.mqh>

//--- Mode d'entrée dans la zone
enum ENUM_ENTRY_MODE
  {
   ENTRY_M15    = 0,   // Confirmation M15 (cassure d'une bougie 15 min)
   ENTRY_M5     = 1,   // Confirmation M5 (cassure d'une bougie 5 min)
   ENTRY_DIRECT = 2    // Entrée directe dès que le prix touche la zone
  };

//--- Réglages
input group "Envoi des données XM vers GitHub"
input string GitHubToken        = "";    // Jeton GitHub (fine-grained, Contents : Read and write)
input string GitHubRepo         = "kidimig/trading-plan"; // Dépôt GitHub
input string DataBranch         = "live";  // Branche où écrire xm.csv
input int    PushMinutes        = 15;    // Envoi des données toutes les X minutes
input string DataSymbols        = "GOLD#,SILVER#,BRENTCash#,OILCash#,NGASCash#,US500Cash#,US100Cash#,EURUSD#,GBPUSD#,USDJPY#"; // Symboles envoyés

input group "Plan et gestion du risque"
input ENUM_ENTRY_MODE EntryMode = ENTRY_M5; // Mode d'entrée dans la zone (cassures ; les rebonds suivent RebondM1)
input bool   RebondM1           = true;  // PlanExecutorM1 : les zones de rebond se confirment en M1 (les cassures restent en EntryMode)
input bool   RebondDirect       = true;  // v1.61 : rebonds : entrée dès que le prix touche le bord de la zone, stop du plan (false = preuve M1 comme avant)
input int    M1StructBars       = 5;     // Niveau de preuve M1 : plus bas (vente) ou plus haut (achat) des N bougies M1 avant le sommet
input double M1WickMinRatio     = 0.5;   // Mèche de rejet M1 dans la zone : au moins cette part de la bougie (0 = sans)
input bool   M1RequireM5Dir     = true;  // Signal M1 : la bougie M5 en cours doit aller dans le sens du trade
input double M1SpreadMaxPct     = 20;    // Signal M1 : spread maximum en % de la hauteur de la bougie de signal (0 = sans)
input string PlanURL            = "https://raw.githubusercontent.com/kidimig/trading-plan/main/plan.csv"; // Adresse du plan
input double RiskPercent        = 1.0;   // Risque par trade (% du solde)
input int    MaxPositions       = 2;     // Positions ouvertes maximum en même temps
input int    PriorityZones      = 0;     // 0 = tous les marchés ; N = seuls les N premiers marchés du plan entrent (rebond et cassure ensemble, un marché refusé laisse sa place)
input bool   PriorityNeedsGain  = true;  // v1.59 : un marché qui ne peut pas viser le gain minimum (marge du compte) ne prend pas de place prioritaire
input double ZoneNearATR        = 0.12;  // v1.59 : zone de rebond touchée dès que le prix arrive à X fois l'ATR D1 de son bord (0 = bord exact)
input int    MaxLossesPerDay    = 2;     // Arrêt pour la journée après N pertes
input double MinRR              = 1.5;   // Ratio gain/risque minimum à l'entrée
input bool   DayFilter          = true;  // v1.48 : vente seulement sous l'ouverture du jour, achat seulement au-dessus
input bool   BreakoutZones      = true;  // v1.51 : jouer les lignes CASSURE du plan (entrée sur cassure d'un niveau)
input double MinStopATR         = 0.3;   // Stop minimum en fraction du mouvement moyen d'une journée (ATR D1)
input double ConfirmMaxATR      = 0.25;  // v1.54 : preuve M5 au plus à cette fraction de l'ATR D1 du sommet (0 = sans limite)
input double MinGainMoney       = 50;    // Gain minimum visé au TP (devise du compte), 0 = pas de minimum
input double LockTriggerR       = 0.5;   // CASSURES : verrouiller quand le gain atteint X fois le risque du trade (0 = montant fixe ci-dessous)
input double LockKeepR          = 0.25;  // CASSURES : gain garanti, en fois le risque du trade
input double RebLockTriggerR    = 1.5;   // v1.61 REBONDS : verrouiller quand le gain atteint X fois le risque (0 = même verrou que les cassures)
input double RebLockKeepR       = 0.75;  // v1.61 REBONDS : gain garanti, en fois le risque du trade
input double LockTriggerMoney   = 70;    // Verrou en montant fixe, à partir de (devise du compte) : seulement si le verrou en fois le risque est à 0
input double LockKeepMoney      = 50;    // Verrou en montant fixe : gain garanti (devise du compte)
input bool   Paused             = false; // Pause : aucune nouvelle entrée
input bool   AllowRealAccount   = false; // Autoriser le trading sur un compte réel
input int    PollMinutes        = 5;     // Relecture du plan (minutes)
input int    EntryStartHour     = 3;     // Entrées autorisées à partir de (heure Cayenne)
input int    EntryEndHour       = 16;    // Entrées autorisées jusqu'à (heure Cayenne)
input int    FridayCloseHour    = 16;    // Vendredi : tout fermer à (heure Cayenne)
input int    NewsMinutes        = 30;    // Pas d'entrée X min avant/après une annonce
input int    CayenneUtcOffset   = -3;    // Décalage horaire de Cayenne par rapport à UTC
input long   Magic              = 20261012; // Numéro magique de l'EA

input group "Suivi des positions ouvertes"
input bool   TrailEnabled       = true;  // Sortie quand l'élan s'essouffle (SL qui suit les creux/sommets H1)
input double TrailStartR        = 0.5;   // CASSURES : activer le suivi quand le gain atteint X fois le risque
input double RebTrailStartR     = 1.5;   // v1.61 REBONDS : activer le suivi quand le gain atteint X fois le risque
input int    TrailBarsH1        = 2;     // SL derrière le plus bas/haut des N dernières bougies H1
input bool   ActionsEnabled     = true;  // Exécuter les ordres de Claude (actions.csv)
input string ActionsURL         = "https://raw.githubusercontent.com/kidimig/trading-plan/main/actions.csv"; // Adresse des ordres de Claude

input group "Réveil de Claude (routine déclenchée par API)"
input bool   RoutineEnabled     = true;  // Réveiller Claude quand il se passe quelque chose sur un trade
input string RoutineURL         = "";    // Adresse de la routine (…/routines/trig_…/fire)
input string RoutineToken       = "";    // Jeton de la routine (sk-ant-oat01-…)
input int    RoutineMinMinutes  = 10;    // Délai minimum entre deux réveils (minutes)
input int    RoutineMaxPerDay   = 30;    // Réveils maximum par jour
input bool   RoutineTest        = false; // Envoyer un réveil de test au démarrage (remettre à false ensuite)

input group "Feu vert de Claude avant chaque entrée (v1.49)"
input bool   ConfirmEntries     = true;  // Avant d'entrer, demander GO ou NON à Claude (réveil de la routine)
input int    ConfirmTimeoutMin  = 30;    // Sans réponse après X minutes : demande abandonnée, pas d'entrée
input int    ConfirmMaxAsk      = 2;     // Demandes maximum par zone et par jour

input group "Feu vert anticipé (v1.56)"
input bool   ArmEnabled         = true;  // Demander le feu vert dès que le prix touche la zone : l'EA entre ensuite à la seconde du signal
input int    ArmValidMin        = 30;    // Validité du feu vert anticipé après le GO de Claude (minutes)
input double ArmBreakoutATR     = 0.15;  // Cassure : demander le feu vert quand le prix est à moins de X fois l'ATR D1 du niveau

input group "Indices US (v1.57)"
input string IndexSymbols       = "US500Cash#,US100Cash#"; // Indices sans entrée avant l'ouverture de Wall Street (vide = sans règle)
input string IndexOpenNY        = "09:30"; // Ouverture de Wall Street, heure de New York (été/hiver calculés par l'EA)
input int    IndexDelayMin      = 0;     // Minutes d'attente en plus après l'ouverture

input group "Alerte mouvement brutal (v1.50)"
input bool   FastMoveAlert      = true;  // Réveiller Claude tout de suite si le prix part fort contre une position
input double FastMoveATR        = 0.5;   // Seuil : fraction du mouvement moyen d'une journée (ATR D1)
input int    FastMoveMinutes    = 15;    // ... parcourue en moins de X minutes

input group "Coup du mois (une zone COUP par mois, en pyramide)"
input bool   CoupEnabled        = true;  // Jouer la zone marquée COUP dans le plan (une seule fois par mois)
input double CoupRiskPercent    = 30;    // Risque de la mise de départ (% du solde)
input int    CoupMaxAdds        = 3;     // Nombre d'ajouts maximum (pyramide)
input double CoupAddFactor      = 0.5;   // Taille de chaque ajout (fraction de la mise de départ)
input double CoupAddStepR       = 1.0;   // Un ajout tous les X fois le risque de départ
input bool   CoupBreakout       = true;  // v1.59/v1.60 : la ligne « CASSURE COUP » du marché du coup devient le coup si elle entre la première (une ligne CASSURE simple reste une cassure normale)

//--- Une zone du plan
struct Zone
  {
   string            sym;
   int               dir;          // 1 = achat, -1 = vente
   double            zlo, zhi;     // zone d'entrée
   double            slDay;        // stop journalier (invalidation)
   double            tp, tp1;
   bool              touched;
   double            extreme;      // plus haut (vente) / plus bas (achat) depuis l'entrée en zone
   datetime          extremeTime;
   double            structLevel;  // niveau dont la cassure M15 confirme le retournement
   datetime          lastBar;      // dernière bougie M15 traitée
   bool              done;
   string            status;
   bool              coup;         // v1.45 : zone « coup du mois » (8e colonne COUP)
   bool              cassure;      // v1.51 : entrée sur cassure (8e colonne CASSURE)
   bool              cassureCoup;  // v1.60 : 8e colonne « CASSURE COUP » = cette cassure peut devenir le coup du mois
   bool              wick;         // M1 : mèche de rejet M1 vue dans la zone
   bool              reserve;      // v1.47 : zone en réserve (hors des PriorityZones premières)
   long              reqId;        // v1.49 : numéro de la demande de feu vert
   datetime          reqTime;      // v1.49 : heure de la demande
   int               reqState;     // v1.49 : 0 aucune, 1 en attente, 2 GO reçu, 3 NON reçu
   int               reqCount;     // v1.49 : demandes faites aujourd'hui pour cette zone
   long              armId;        // v1.56 : numéro de la demande de feu vert anticipé
   datetime          armTime;      // v1.56 : heure de la demande
   datetime          armUntil;     // v1.56 : fin de validité du GO anticipé
   int               armState;     // v1.56 : 0 aucune, 1 demandée, 2 armée (GO reçu)
   int               armCount;     // v1.56 : demandes anticipées faites aujourd'hui pour cette zone
   double            gainMax;      // v1.59 : gain maximal au TP permis par la marge et le risque (-1 = inconnu)
  };

Zone     zones[];
string   planDate   = "";
datetime newsTimes[];
datetime lastPoll   = 0;
string   lastError  = "";
CTrade   trade;
datetime lastPush   = 0;
bool     pushNeeded = false;
string   pushStatus = "";
string   actionStatus = "";
string   routineStatus = "";
string   lockStatus    = "";   // v1.52 : dernier verrouillage de gain (réussi, réduit ou refusé)
string   pendingFire   = "";
datetime lastFire      = 0;
int      firesToday    = 0;
string   fireDay       = "";
bool     urgentFire    = false;   // v1.49 : une demande de feu vert part sans attendre le délai minimum
datetime lastActPoll   = 0;
long     reqSeq        = 0;

//+------------------------------------------------------------------+
datetime CayenneNow() { return TimeGMT() + CayenneUtcOffset * 3600; }

// Unité de temps utilisée pour la confirmation (M5 aussi pour l'entrée directe : sert à l'ATR)
ENUM_TIMEFRAMES EntryTF() { return (EntryMode == ENTRY_M15) ? PERIOD_M15 : PERIOD_M5; }

string EntryModeName()
  {
   if(RebondDirect && EntryMode != ENTRY_DIRECT)
      return "rebonds au bord de la zone / cassures " + TfName();
   if(RebondM1 && EntryMode != ENTRY_DIRECT)
      return "rebonds M1 / cassures " + TfName();
   if(EntryMode == ENTRY_M15)
      return "confirmation M15";
   if(EntryMode == ENTRY_M5)
      return "confirmation M5";
   return "entrée directe";
  }

string TfName() { return (EntryMode == ENTRY_M15) ? "M15" : "M5"; }

// PlanExecutorM1 : une zone de rebond se confirme en M1, une cassure garde l'unité de temps d'EntryMode
// v1.61 : un rebond entre directement au bord de la zone (RebondDirect), sauf le coup du mois qui garde sa preuve
bool IsDirectZone(const Zone &z)
  {
   if(z.cassure)
      return false;
   return EntryMode == ENTRY_DIRECT || (RebondDirect && !IsCoupZone(z));
  }
bool IsM1Zone(const Zone &z) { return RebondM1 && !z.cassure && !IsDirectZone(z); }
ENUM_TIMEFRAMES ZoneTF(const Zone &z) { return IsM1Zone(z) ? PERIOD_M1 : EntryTF(); }
string ZoneTfName(const Zone &z) { return IsDirectZone(z) ? "au bord de la zone" : (IsM1Zone(z) ? "M1" : TfName()); }

// Mèche de rejet M1 : mèche haute (vente) ou basse (achat) d'au moins M1WickMinRatio de la bougie
bool IsRejectionM1(const MqlRates &b, int dir)
  {
   if(M1WickMinRatio <= 0)
      return true;
   double rng = b.high - b.low;
   if(rng <= 0)
      return false;
   double wick = (dir == -1) ? b.high - MathMax(b.open, b.close) : MathMin(b.open, b.close) - b.low;
   return wick / rng >= M1WickMinRatio;
  }

string TodayCayenne()
  {
   string d = TimeToString(CayenneNow(), TIME_DATE); // AAAA.MM.JJ
   StringReplace(d, ".", "-");
   return d;
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   trade.SetExpertMagicNumber(Magic);
   trade.SetDeviationInPoints(30);
   EventSetTimer((RebondM1 || RebondDirect) ? 10 : 60);   // PlanExecutorM1 : prix et bougies M1 lus toutes les 10 s
   PollPlan();
   if(RoutineTest)
      QueueFire("Test de connexion envoyé par l'EA au démarrage. Vérifie juste que tu lis bien xm.csv, puis réponds « Réveil OK » en une ligne avec le solde du compte.");
   UpdateComment();
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   Comment("");
  }

//+------------------------------------------------------------------+
datetime lastFullTick = 0;              // PlanExecutorM1 : dernier passage complet (toutes les 60 s)

void OnTimer()
  {
   // PlanExecutorM1 : la minuterie tourne toutes les 10 s pour lire chaque bougie M1 ; tout le reste
   // (plan, ordres, positions, réveils, mémoire, envoi) garde son rythme d'une minute
   bool fullTick = (TimeLocal() - lastFullTick >= 60);
   if(!fullTick)
     {
      SendPendingFire();
      if(PlanIsToday())
        {
         for(int i = 0; i < ArraySize(zones); i++)
            ProcessZone(zones[i]);
         ProcessConfirm();
        }
      return;
     }
   lastFullTick = TimeLocal();

   if(TimeLocal() - lastPoll >= PollMinutes * 60)
     {
      PollPlan();
      PollActions();
      lastActPoll = TimeLocal();
     }
   else
      if(WaitingConfirm() && TimeLocal() - lastActPoll >= 60)
        {
         PollActions();                 // v1.49 : réponse de Claude attendue : on relit actions.csv chaque minute
         lastActPoll = TimeLocal();
        }

   ManagePositions();
   CheckEvents();
   SendPendingFire();

   if(PlanIsToday())
     {
      MarkReserve();
      for(int i = 0; i < ArraySize(zones); i++)
         ProcessZone(zones[i]);
      ProcessConfirm();
      SaveZoneState();                 // v1.57
     }

   if(GitHubToken != "")
     {
      MqlDateTime t;
      TimeToStruct(CayenneNow(), t);
      int every = (t.day_of_week == 0 || t.day_of_week == 6) ? 360 : PushMinutes; // week-end : toutes les 6 h
      long since = (long)(TimeLocal() - lastPush);
      if(since >= every * 60 || (pushNeeded && since >= 60))
         PushData();
     }
   else
      pushStatus = "envoi des données désactivé (pas de jeton GitHub)";

   UpdateComment();
  }

// Un trade vient d'être exécuté (EA ou manuel) : on renvoie les données au prochain passage
void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
  {
   if(trans.type == TRADE_TRANSACTION_DEAL_ADD)
      pushNeeded = true;
  }

//+------------------------------------------------------------------+
//| Téléchargement et lecture du plan                                |
//+------------------------------------------------------------------+
void PollPlan()
  {
   lastPoll = TimeLocal();
   char   post[], result[];
   string headers;
   string url = PlanURL + "?t=" + IntegerToString((long)TimeGMT()); // contourne le cache
   string req = (GitHubToken != "") ? "Authorization: token " + GitHubToken + "\r\n" : ""; // permet un dépôt privé
   ResetLastError();
   int code = WebRequest("GET", url, req, 10000, post, result, headers);
   if(code == -1)
     {
      lastError = "WebRequest refusé (erreur " + IntegerToString(GetLastError()) +
                  ") : ajoute https://raw.githubusercontent.com dans Outils > Options > Expert Advisors";
      return;
     }
   if(code != 200)
     {
      lastError = "Plan introuvable (HTTP " + IntegerToString(code) + ")";
      return;
     }
   lastError = "";
   ParsePlan(CharArrayToString(result, 0, WHOLE_ARRAY, CP_UTF8));
  }

void ParsePlan(string text)
  {
   StringReplace(text, "\r", "");
   string lines[];
   int n = StringSplit(text, '\n', lines);

   string newDate = "";
   datetime news[];
   Zone newZones[];

   for(int i = 0; i < n; i++)
     {
      string line = lines[i];
      StringTrimLeft(line);
      StringTrimRight(line);
      if(line == "")
         continue;
      string f[];
      int k = StringSplit(line, ';', f);
      if(k < 2)
         continue;

      if(f[0] == "#date")
        {
         newDate = f[1];
         continue;
        }
      if(f[0] == "#news")
        {
         string t = f[1];
         StringReplace(t, "-", ".");
         int m = ArraySize(news);
         ArrayResize(news, m + 1);
         news[m] = StringToTime(t);
         continue;
        }
      if(StringGetCharacter(line, 0) == '#' || k < 7)
         continue;

      Zone z;
      z.sym   = f[0];
      z.dir   = (f[1] == "BUY") ? 1 : ((f[1] == "SELL") ? -1 : 0);
      z.zlo   = StringToDouble(f[2]);
      z.zhi   = StringToDouble(f[3]);
      z.slDay = StringToDouble(f[4]);
      z.tp    = StringToDouble(f[5]);
      z.tp1   = StringToDouble(f[6]);
      if(z.dir == 0 || z.zlo <= 0 || z.zhi <= 0 || z.slDay <= 0 || z.tp <= 0)
         continue;
      if(z.zlo > z.zhi)
        {
         double tmp = z.zlo;
         z.zlo = z.zhi;
         z.zhi = tmp;
        }
      if(!SymbolSelect(z.sym, true))
        {
         lastError = "Symbole inconnu dans le plan : " + z.sym;
         continue;
        }
      z.touched     = false;
      z.extreme     = 0;
      z.extremeTime = 0;
      z.structLevel = 0;
      z.lastBar     = iTime(z.sym, EntryTF(), 0);
      z.done        = false;
      z.status      = "en attente de la zone";
      z.coup        = (k >= 8 && StringFind(f[7], "COUP") == 0);
      z.cassure     = (k >= 8 && StringFind(f[7], "CASSURE") == 0);
      z.cassureCoup = (z.cassure && StringFind(f[7], "COUP") > 0);
      z.wick        = false;
      z.lastBar     = iTime(z.sym, ZoneTF(z), 0);
      if(z.cassure && !BreakoutZones)
         continue;                  // lignes CASSURE ignorées si l'option est coupée
      z.reserve     = false;
      z.reqId       = 0;
      z.reqTime     = 0;
      z.reqState    = 0;
      z.reqCount    = 0;
      z.armId       = 0;
      z.armTime     = 0;
      z.armUntil    = 0;
      z.armState    = 0;
      z.armCount    = 0;
      z.gainMax     = -1;
      if(z.coup)
         z.status = "COUP DU MOIS : en attente de la zone";
      if(z.cassure)
         z.status = "CASSURE : en attente de la cassure du niveau " +
                    DoubleToString(z.dir == -1 ? z.zhi : z.zlo, SymDigits(z.sym));
      int m = ArraySize(newZones);
      ArrayResize(newZones, m + 1);
      newZones[m] = z;
     }

   if(newDate == "")
     {
      lastError = "Plan sans ligne #date";
      return;
     }
   // Même date : mise à jour en cours de journée (contrôle de 10h15).
   // Les zones inchangées gardent leur état, les zones retirées sont annulées, les nouvelles ajoutées.
   if(newDate == planDate)
     {
      for(int a = 0; a < ArraySize(zones); a++)
        {
         bool kept = false;
         for(int b = 0; b < ArraySize(newZones); b++)
            if(ZoneKey(zones[a]) == ZoneKey(newZones[b]))
               kept = true;
         if(!kept && !zones[a].done)
           {
            zones[a].done   = true;
            zones[a].status = "retirée par le contrôle de 10h15";
            Print(zones[a].sym, " : zone retirée du plan");
           }
        }
      for(int b = 0; b < ArraySize(newZones); b++)
        {
         bool known = false;
         for(int a = 0; a < ArraySize(zones); a++)
            if(ZoneKey(zones[a]) == ZoneKey(newZones[b]))
               known = true;
         if(!known)
           {
            int m = ArraySize(zones);
            ArrayResize(zones, m + 1);
            zones[m] = newZones[b];
            Print(newZones[b].sym, " : nouvelle zone ajoutée au plan");
           }
        }
      int nn2 = ArraySize(news);
      ArrayResize(newsTimes, nn2);
      for(int j = 0; j < nn2; j++)
         newsTimes[j] = news[j];
      return;
     }

   planDate = newDate;
   int nz = ArraySize(newZones);
   ArrayResize(zones, nz);
   for(int j = 0; j < nz; j++)
      zones[j] = newZones[j];
   int nn = ArraySize(news);
   ArrayResize(newsTimes, nn);
   for(int j = 0; j < nn; j++)
      newsTimes[j] = news[j];
   Print("Nouveau plan du ", planDate, " : ", ArraySize(zones), " zone(s)");
   LoadZoneState();                    // v1.57 : redémarrage dans la journée : on reprend l'état des zones
  }

bool PlanIsToday() { return planDate != "" && planDate == TodayCayenne(); }

//+------------------------------------------------------------------+
//| v1.57 : heure de New York (heure d'été du 2e dimanche de mars au  |
//| 1er dimanche de novembre) et règle d'ouverture des indices US     |
//+------------------------------------------------------------------+
int SundayOf(int year, int month, int nth)
  {
   MqlDateTime t;
   ZeroMemory(t);
   t.year = year;
   t.mon  = month;
   t.day  = 1;
   MqlDateTime d;
   TimeToStruct(StructToTime(t), d);
   return 1 + (7 - d.day_of_week) % 7 + 7 * (nth - 1);
  }

bool UsDst(datetime utc)
  {
   MqlDateTime t;
   TimeToStruct(utc, t);
   MqlDateTime a;
   ZeroMemory(a);
   a.year = t.year;
   a.mon  = 3;
   a.day  = SundayOf(t.year, 3, 2);
   a.hour = 7;                         // 2h heure d'hiver de New York = 7h UTC
   MqlDateTime b;
   ZeroMemory(b);
   b.year = t.year;
   b.mon  = 11;
   b.day  = SundayOf(t.year, 11, 1);
   b.hour = 6;                         // 2h heure d'été de New York = 6h UTC
   return utc >= StructToTime(a) && utc < StructToTime(b);
  }

datetime NewYorkNow() { datetime u = TimeGMT(); return u + (UsDst(u) ? -4 : -5) * 3600; }

bool IsIndexSymbol(const string sym)
  {
   if(IndexSymbols == "")
      return false;
   string list[];
   int n = StringSplit(IndexSymbols, ',', list);
   for(int i = 0; i < n; i++)
     {
      string x = list[i];
      StringTrimLeft(x);
      StringTrimRight(x);
      if(x == sym)
         return true;
     }
   return false;
  }

// Vide si l'entrée est permise, sinon la raison (avant l'ouverture de Wall Street)
string IndexBlock(const string sym)
  {
   if(!IsIndexSymbol(sym))
      return "";
   string hm[];
   if(StringSplit(IndexOpenNY, ':', hm) != 2)
      return "";
   int openMin = (int)StringToInteger(hm[0]) * 60 + (int)StringToInteger(hm[1]) + MathMax(0, IndexDelayMin);
   MqlDateTime ny;
   TimeToStruct(NewYorkNow(), ny);
   if(ny.hour * 60 + ny.min >= openMin)
      return "";
   datetime cayOpen = CayenneNow() + (openMin - (ny.hour * 60 + ny.min)) * 60;
   return "pas d'entrée sur les indices US avant l'ouverture de Wall Street (" + TimeToString(cayOpen, TIME_MINUTES) +
          " heure de Cayenne), zone gardée";
  }

//+------------------------------------------------------------------+
//| v1.57 : mémoire des zones, pour retrouver l'état après un         |
//| redémarrage de l'EA (mise à jour, VPS, MT5 relancé)               |
//+------------------------------------------------------------------+
string StateFile() { return "PlanExecutor_zones_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + ".csv"; }

void SaveZoneState()
  {
   if(planDate == "")
      return;
   int h = FileOpen(StateFile(), FILE_WRITE | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
      return;
   FileWriteString(h, "#date\t" + planDate + "\n");
   for(int i = 0; i < ArraySize(zones); i++)
     {
      string st = zones[i].status;
      StringReplace(st, "\t", " ");
      StringReplace(st, "\n", " ");
      FileWriteString(h, ZoneKey(zones[i]) + "\t" + (zones[i].touched ? "1" : "0") + "\t" +
                      DoubleToString(zones[i].extreme, 8) + "\t" + IntegerToString((long)zones[i].extremeTime) + "\t" +
                      DoubleToString(zones[i].structLevel, 8) + "\t" + (zones[i].done ? "1" : "0") + "\t" + st + "\t" +
                      IntegerToString(zones[i].reqId) + "\t" + IntegerToString((long)zones[i].reqTime) + "\t" +
                      IntegerToString(zones[i].reqState) + "\t" + IntegerToString(zones[i].reqCount) + "\t" +
                      IntegerToString(zones[i].armId) + "\t" + IntegerToString((long)zones[i].armTime) + "\t" +
                      IntegerToString((long)zones[i].armUntil) + "\t" + IntegerToString(zones[i].armState) + "\t" +
                      IntegerToString(zones[i].armCount) + "\n");
     }
   FileClose(h);
  }

void LoadZoneState()
  {
   if(!FileIsExist(StateFile()))
      return;
   int h = FileOpen(StateFile(), FILE_READ | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
      return;
   string first = FileReadString(h);
   string fd[];
   if(StringSplit(first, '\t', fd) < 2 || fd[0] != "#date" || fd[1] != planDate)
     {
      FileClose(h);                    // mémoire d'un autre jour : on l'ignore
      return;
     }
   int restored = 0;
   while(!FileIsEnding(h))
     {
      string f[];
      if(StringSplit(FileReadString(h), '\t', f) < 16)
         continue;
      for(int i = 0; i < ArraySize(zones); i++)
        {
         if(ZoneKey(zones[i]) != f[0])
            continue;
         zones[i].touched     = (f[1] == "1");
         zones[i].extreme     = StringToDouble(f[2]);
         zones[i].extremeTime = (datetime)StringToInteger(f[3]);
         zones[i].structLevel = StringToDouble(f[4]);
         zones[i].done        = (f[5] == "1");
         zones[i].status      = f[6];
         zones[i].reqId       = StringToInteger(f[7]);
         zones[i].reqTime     = (datetime)StringToInteger(f[8]);
         zones[i].reqState    = (int)StringToInteger(f[9]);
         zones[i].reqCount    = (int)StringToInteger(f[10]);
         zones[i].armId       = StringToInteger(f[11]);
         zones[i].armTime     = (datetime)StringToInteger(f[12]);
         zones[i].armUntil    = (datetime)StringToInteger(f[13]);
         zones[i].armState    = (int)StringToInteger(f[14]);
         zones[i].armCount    = (int)StringToInteger(f[15]);
         restored++;
        }
     }
   FileClose(h);
   if(restored > 0)
      Print("Mémoire des zones retrouvée après redémarrage : ", restored, " zone(s)");
  }

string ZoneKey(const Zone &z)
  {
   return z.sym + "|" + IntegerToString(z.dir) + "|" + DoubleToString(z.zlo, 5) + "|" + DoubleToString(z.zhi, 5) + "|" +
          DoubleToString(z.slDay, 5) + "|" + DoubleToString(z.tp, 5) + (z.cassure ? "|C" : "");
  }

//+------------------------------------------------------------------+
//| Logique d'une zone : entrée en zone puis cassure M15             |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| v1.47 : zones prioritaires et zones de réserve                    |
//| Les zones du plan sont dans l'ordre du classement. Une zone prend |
//| une place tant qu'elle attend une entrée ou que sa position est   |
//| ouverte. Une zone annulée, refusée (lot minimum trop gros) ou     |
//| dont la position est fermée libère sa place : la suivante passe   |
//| de la réserve aux prioritaires.                                   |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| v1.49 : feu vert de Claude avant chaque entrée                    |
//+------------------------------------------------------------------+
bool UseConfirm()
  {
   return ConfirmEntries && RoutineEnabled && ActionsEnabled && RoutineURL != "" && RoutineToken != "" &&
          firesToday < RoutineMaxPerDay;
  }

bool WaitingConfirm()
  {
   for(int i = 0; i < ArraySize(zones); i++)
      if(!zones[i].done && (zones[i].reqState == 1 || zones[i].reqState == 2 || zones[i].armState == 1))
         return true;
   return false;
  }

//+------------------------------------------------------------------+
//| v1.56 : feu vert anticipé                                         |
//| Dès que le prix touche la zone (rebond) ou approche du niveau     |
//| (cassure), l'EA demande le GO à Claude. GO = l'EA entre à la      |
//| seconde du signal pendant ArmValidMin minutes, sans redemander.   |
//| NON = zone refusée pour la journée. Sans réponse : l'EA demande   |
//| au moment du signal, comme avant.                                 |
//+------------------------------------------------------------------+
void RequestArm(Zone &z, double px, const string where)
  {
   if(!ArmEnabled || !UseConfirm() || EntryMode == ENTRY_DIRECT || z.done || z.reserve)
      return;
   if(z.armState != 0 || z.armCount >= 1 || z.reqState != 0)
      return;
   if(BlockReason() != "" || IndexBlock(z.sym) != "")
      return;                           // hors horaires, positions pleines, indices avant l'ouverture... : inutile de demander
   if(IsCoupZone(z))
      return;                           // le coup du mois (et la cassure qui le remplace, v1.59) garde sa demande au moment du signal
   int dg = SymDigits(z.sym);
   reqSeq++;
   z.armId    = (long)TimeGMT() * 10 + (reqSeq % 10);
   z.armTime  = TimeLocal();
   z.armState = 1;
   z.armCount++;
   QueueFire(StringFormat("FEU VERT ANTICIPÉ n°%I64d : %s %s %s, %s (prix %s ; zone %s–%s, SL du plan %s, TP %s). "
                          "Si le contexte est bon, réponds dans %s par <id>;GO;%I64d;0;raison : l'EA entrera à la seconde du signal %s "
                          "pendant %d min, sans redemander (ratio, lot et gain minimum vérifiés au signal). "
                          "<id>;NON;%I64d;0;raison refuse la zone pour la journée. Sans réponse en %d min, l'EA redemandera au moment du signal.\n",
                          z.armId, z.sym, z.dir == -1 ? "VENTE" : "ACHAT", z.cassure ? "SUR CASSURE" : (IsDirectZone(z) ? "SUR REBOND (entrée directe au bord de la zone, sans preuve M1 ni M5 : c'est voulu)" : "SUR REBOND"), where,
                          DoubleToString(px, dg), DoubleToString(z.zlo, dg), DoubleToString(z.zhi, dg),
                          DoubleToString(z.slDay, dg), DoubleToString(z.tp, dg), ActionsFileName(), z.armId, ZoneTfName(z),
                          ArmValidMin, z.armId, ConfirmTimeoutMin));
   urgentFire = true;
   pushNeeded = true;
  }

string ArmTag(const Zone &z)
  {
   if(z.done)
      return "";
   if(z.armState == 1)
      return StringFormat(" · feu vert anticipé demandé (n°%I64d)", z.armId);
   if(z.armState == 2)
      return " · feu vert anticipé : armé jusqu'à " + TimeToString(CayenneNow() + (z.armUntil - TimeLocal()), TIME_MINUTES);
   return "";
  }

// GO reçu : on entre dès que les conditions sont bonnes ; délai dépassé : la demande tombe
void ProcessConfirm()
  {
   for(int i = 0; i < ArraySize(zones); i++)
     {
      // v1.56 : feu vert anticipé sans réponse ou arrivé au bout de sa validité
      if(zones[i].armState == 1 && TimeLocal() - zones[i].armTime > ConfirmTimeoutMin * 60)
        {
         zones[i].armState = 0;
         Print(zones[i].sym, StringFormat(" : pas de réponse au feu vert anticipé n°%I64d, l'EA demandera au signal", zones[i].armId));
         pushNeeded = true;
        }
      if(zones[i].armState == 2 && TimeLocal() > zones[i].armUntil)
        {
         zones[i].armState = 0;
         Print(zones[i].sym, StringFormat(" : feu vert anticipé n°%I64d expiré sans signal", zones[i].armId));
         pushNeeded = true;
        }
      if(zones[i].done || (zones[i].reqState != 1 && zones[i].reqState != 2))
         continue;
      if(TimeLocal() - zones[i].reqTime > ConfirmTimeoutMin * 60)
        {
         zones[i].status = (zones[i].reqState == 1)
                           ? StringFormat("pas de réponse de Claude en %d min (demande n°%I64d) : pas d'entrée, la zone reste active", ConfirmTimeoutMin, zones[i].reqId)
                           : StringFormat("GO n°%I64d expiré sans conditions d'entrée valables : la zone reste active", zones[i].reqId);
         zones[i].reqState = 0;
         pushNeeded = true;
         continue;
        }
      if(zones[i].reqState == 2)
        {
         MqlRates r[];
         ArraySetAsSeries(r, true);
         if(CopyRates(zones[i].sym, ZoneTF(zones[i]), 0, 30, r) >= 20)
           {
            TryEnter(zones[i], r);
            TagBreakout(zones[i]);
           }
        }
     }
  }

string HandleConfirm(const string act, long id, const string why)
  {
   for(int i = 0; i < ArraySize(zones); i++)
     {
      if(zones[i].reqId != id)
         continue;
      if(zones[i].reqState != 1)
         return act + " n°" + IntegerToString(id) + " ignoré : demande déjà traitée ou expirée";
      if(act == "GO")
        {
         zones[i].reqState = 2;
         zones[i].status   = "GO de Claude reçu (" + why + ") : entrée en cours";
         return "GO n°" + IntegerToString(id) + " pour " + zones[i].sym + " (" + why + ")";
        }
      zones[i].reqState = 3;
      zones[i].done     = true;
      zones[i].status   = "refusée par Claude (" + why + ")";
      return "NON n°" + IntegerToString(id) + " pour " + zones[i].sym + " (" + why + ")";
     }
   // v1.56 : réponse à un feu vert anticipé
   for(int i = 0; i < ArraySize(zones); i++)
     {
      if(zones[i].armId != id || id == 0)
         continue;
      if(zones[i].armState != 1 || zones[i].done)
         return act + " n°" + IntegerToString(id) + " ignoré : feu vert anticipé déjà traité ou expiré";
      if(act == "GO")
        {
         zones[i].armState = 2;
         zones[i].armUntil = TimeLocal() + ArmValidMin * 60;
         return "GO anticipé n°" + IntegerToString(id) + " pour " + zones[i].sym + ", valable " +
                IntegerToString(ArmValidMin) + " min (" + why + ")";
        }
      zones[i].armState = 0;
      zones[i].done     = true;
      zones[i].status   = "refusée par Claude au feu vert anticipé (" + why + ")";
      return "NON anticipé n°" + IntegerToString(id) + " pour " + zones[i].sym + " (" + why + ")";
     }
   return act + " n°" + IntegerToString(id) + " ignoré : demande inconnue";
  }

// v1.59 : le marché porte la ligne COUP du plan du jour
bool CoupMarket(const string sym)
  {
   for(int i = 0; i < ArraySize(zones); i++)
      if(zones[i].coup && zones[i].sym == sym)
         return true;
   return false;
  }

// v1.59 : cette zone joue le coup du mois : la ligne COUP, ou la ligne CASSURE du même marché
// (si la cassure entre la première, elle devient le coup au lieu de l'annuler)
// v1.60 : seulement une ligne marquée « CASSURE COUP » ; une ligne CASSURE simple reste normale
bool IsCoupZone(const Zone &z)
  {
   if(!CoupEnabled || CoupUsedThisMonth())
      return false;
   if(z.coup)
      return true;
   return CoupBreakout && z.cassure && z.cassureCoup && CoupMarket(z.sym);
  }

// v1.59 : gain maximal au TP qu'une zone peut viser, en devise du compte : le lot le plus gros que
// permettent à la fois le risque (avec le stop le plus serré possible, MinStopATR × ATR D1) et la marge
// libre (même plafond que LotsForRisk). -1 = données XM illisibles (la zone n'est pas écartée).
double MaxGainMoney(const Zone &z)
  {
   string sym       = z.sym;
   double tickSize  = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   double tickValue = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
   double vMin      = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
   double vMax      = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
   double vStep     = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
   if(tickSize <= 0 || tickValue <= 0 || vStep <= 0)
      return -1;
   double entry  = (z.dir == -1) ? z.zlo : z.zhi;      // prix d'entrée du plan (le moins bon pour une cassure)
   double tpDist = MathAbs(z.tp - entry);
   double slDist = MathAbs(z.slDay - entry);
   if(tpDist <= 0 || slDist <= 0)
      return 0;
   bool   coupZ     = IsCoupZone(z);
   double riskPct   = coupZ ? CoupRiskPercent : RiskPercent;
   double riskMoney = AccountInfoDouble(ACCOUNT_BALANCE) * riskPct / 100.0;
   double minDist   = MinStopATR * AtrD1(sym);
   double bestStop  = (minDist > 0 && !IsDirectZone(z)) ? MathMin(slDist, minDist) : slDist;   // v1.61 : entrée directe = stop du plan
   double lotsRisk  = riskMoney / (bestStop / tickSize * tickValue);
   double price     = (z.dir == 1) ? SymbolInfoDouble(sym, SYMBOL_ASK) : SymbolInfoDouble(sym, SYMBOL_BID);
   double marginPerLot = 0;
   if(price <= 0 || !OrderCalcMargin(z.dir == 1 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, sym, 1.0, price, marginPerLot) || marginPerLot <= 0)
      return -1;
   int    slots      = coupZ ? 1 : MathMax(1, MaxPositions - CountPositions(""));
   double lotsMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE) * 0.9 / slots / marginPerLot;
   double lots = MathMin(MathMin(lotsRisk, lotsMargin), vMax);
   lots = MathFloor(lots / vStep + 1e-9) * vStep;
   if(lots < vMin && lotsMargin >= vMin && lotsRisk * 1.5 >= vMin)
      lots = vMin;                                      // même tolérance de 50 % que LotsForRisk
   if(lots < vMin)
      return 0;
   return tpDist / tickSize * tickValue * lots;
  }

// v1.59 : la zone peut-elle viser le gain minimum ? (sans réglage ou sans données : oui)
bool CanReachGain(const Zone &z)
  {
   if(!PriorityNeedsGain || MinGainMoney <= 0 || z.gainMax < 0)
      return true;
   return z.gainMax >= MinGainMoney;
  }

// v1.58 : les places prioritaires vont aux N premiers MARCHÉS du plan (rebond et cassure d'un même
// marché partagent une place). Un marché compte s'il a encore une zone active ou une position ouverte :
// un marché dont toutes les zones sont refusées, invalidées ou terminées laisse sa place au suivant.
// v1.59 : une zone qui ne peut pas viser MinGainMoney avec la marge du compte ne garde pas sa place.
void MarkReserve()
  {
   string counted[];
   if(PriorityZones > 0 && PriorityNeedsGain && MinGainMoney > 0)
      for(int g = 0; g < ArraySize(zones); g++)
         zones[g].gainMax = zones[g].done ? -1 : MaxGainMoney(zones[g]);
   for(int i = 0; i < ArraySize(zones); i++)
     {
      if(PriorityZones <= 0)
        {
         zones[i].reserve = false;
         continue;
        }
      string sym = zones[i].sym;
      int idx = -1;
      for(int k = 0; k < ArraySize(counted); k++)
         if(counted[k] == sym)
           {
            idx = k;
            break;
           }
      if(idx < 0)
        {
         bool alive = (CountPositions(sym) > 0);
         for(int j = 0; j < ArraySize(zones) && !alive; j++)
            if(zones[j].sym == sym && !zones[j].done && CanReachGain(zones[j]))
               alive = true;
         if(alive)
           {
            idx = ArraySize(counted);
            ArrayResize(counted, idx + 1);
            counted[idx] = sym;
           }
        }
      zones[i].reserve = (!zones[i].done && (idx < 0 || idx >= PriorityZones));
     }
  }

//+------------------------------------------------------------------+
//| PlanExecutorM1 : filtres anti-bruit du signal M1 (ceux de         |
//| l'observateur M1) : mèche de rejet vue dans la zone, bougie M5    |
//| en cours dans le sens du trade, spread raisonnable. Un signal      |
//| écarté garde la zone : la bougie M1 suivante peut le redonner.    |
//+------------------------------------------------------------------+
bool M1SignalOk(Zone &z, const MqlRates &r[])
  {
   MqlRates b = r[1];
   int dg = SymDigits(z.sym);
   if(M1WickMinRatio > 0 && !z.wick)
     {
      z.status = "signal M1 écarté : pas de mèche de rejet M1 dans la zone, zone gardée";
      return false;
     }
   if(M1RequireM5Dir)
     {
      int sh = iBarShift(z.sym, PERIOD_M5, b.time, false);
      double o5 = (sh >= 0) ? iOpen(z.sym, PERIOD_M5, sh) : 0;
      if(o5 > 0 && ((z.dir == -1 && b.close >= o5) || (z.dir == 1 && b.close <= o5)))
        {
         z.status = "signal M1 écarté : la bougie M5 en cours va contre le trade, zone gardée";
         return false;
        }
     }
   if(M1SpreadMaxPct > 0)
     {
      double spread = SymbolInfoDouble(z.sym, SYMBOL_ASK) - SymbolInfoDouble(z.sym, SYMBOL_BID);
      if(spread <= 0)
         spread = (double)SymbolInfoInteger(z.sym, SYMBOL_SPREAD) * SymbolInfoDouble(z.sym, SYMBOL_POINT);
      double rng = b.high - b.low;
      if(rng <= 0 || spread > M1SpreadMaxPct / 100.0 * rng)
        {
         z.status = "signal M1 écarté : spread " + DoubleToString(spread, dg) + " pour une bougie de " +
                    DoubleToString(rng, dg) + ", zone gardée";
         return false;
        }
     }
   return true;
  }

void ProcessZone(Zone &z)
  {
   if(z.done)
      return;

   MqlRates r[];
   ArraySetAsSeries(r, true);
   if(CopyRates(z.sym, ZoneTF(z), 0, 30, r) < 20)
      return;

   // v1.51 : zone CASSURE, logique à part
   if(z.cassure)
     {
      ProcessBreakout(z, r);
      return;
     }

   // Entrée directe : on regarde le prix à chaque passage, sans attendre de cassure
   // v1.61 : RebondDirect = bord exact de la zone ; la tolérance ZoneNearATR sert à demander le feu vert avant le contact
   if(IsDirectZone(z))
     {
      double nearD = NearZone(z.sym);
      double tol   = (EntryMode == ENTRY_DIRECT) ? nearD : 0;
      double bid = SymbolInfoDouble(z.sym, SYMBOL_BID);
      double ask = SymbolInfoDouble(z.sym, SYMBOL_ASK);
      if(bid <= 0 || ask <= 0)
         return;
      if(z.dir == -1)
        {
         if(ask >= z.slDay) { z.done = true; z.status = "invalidée (stop journalier touché)"; return; }
         if(bid <= z.tp && !z.touched) { z.done = true; z.status = "objectif atteint sans entrée"; return; }
         if(!z.touched && bid >= z.zlo - nearD && bid < z.zlo - tol)
           {
            z.status = "le prix approche de la zone (" + DoubleToString(z.zlo - bid, SymDigits(z.sym)) + " sous le bord)";
            RequestArm(z, bid, "le prix approche de la zone (" + DoubleToString(z.zlo - bid, SymDigits(z.sym)) + " sous le bord)");
           }
         if(bid >= z.zlo - tol && bid <= z.zhi)
           {
            z.touched = true;
            z.extreme = bid;
            TryEnter(z, r);
           }
         else
            if(z.touched && !z.done)
               z.status = "zone quittée, attente d'un retour dans la zone";
        }
      else
        {
         if(bid <= z.slDay) { z.done = true; z.status = "invalidée (stop journalier touché)"; return; }
         if(bid >= z.tp && !z.touched) { z.done = true; z.status = "objectif atteint sans entrée"; return; }
         if(!z.touched && ask <= z.zhi + nearD && ask > z.zhi + tol)
           {
            z.status = "le prix approche de la zone (" + DoubleToString(ask - z.zhi, SymDigits(z.sym)) + " au-dessus du bord)";
            RequestArm(z, ask, "le prix approche de la zone (" + DoubleToString(ask - z.zhi, SymDigits(z.sym)) + " au-dessus du bord)");
           }
         if(ask >= z.zlo && ask <= z.zhi + tol)
           {
            z.touched = true;
            z.extreme = ask;
            TryEnter(z, r);
           }
         else
            if(z.touched && !z.done)
               z.status = "zone quittée, attente d'un retour dans la zone";
        }
      return;
     }

   if(r[1].time <= z.lastBar)
      return;                       // pas de nouvelle bougie clôturée
   z.lastBar = r[1].time;
   MqlRates b = r[1];
   double nearTol = NearZone(z.sym);   // v1.59 : tolérance autour du bord de la zone
   bool   m1      = IsM1Zone(z);       // PlanExecutorM1 : rebond confirmé en M1
   int    last    = m1 ? 1 + MathMax(1, M1StructBars) : 6;

   if(z.dir == -1)
     {
      if(b.high >= z.slDay)  { z.done = true; z.status = "invalidée (stop journalier touché)"; return; }
      if(b.low  <= z.tp && !z.touched) { z.done = true; z.status = "objectif atteint sans entrée"; return; }
      if(b.high >= z.zlo - nearTol)
        {
         bool first = !z.touched;
         if(!z.touched || b.high > z.extreme)
           {
            z.extreme     = b.high;
            z.extremeTime = b.time;
            z.structLevel = CapStruct(z.sym, -1, z.extreme, LowestLow(r, 2, last));
           }
         z.touched = true;
         if(m1 && IsRejectionM1(b, -1))
            z.wick = true;
         z.status  = "dans la zone, attente de cassure " + ZoneTfName(z) + " sous " + DoubleToString(z.structLevel, SymDigits(z.sym));
         if(z.extreme < z.zlo)
            z.status += " (zone approchée à " + DoubleToString(z.zlo - z.extreme, SymDigits(z.sym)) + " de son bord)";
         if(first || z.armCount == 0)
            RequestArm(z, b.close, z.extreme < z.zlo ? "le prix arrive au bord de la zone (" + DoubleToString(z.zlo - z.extreme, SymDigits(z.sym)) + " sous la zone)"
                                                     : "le prix est dans la zone");
        }
      if(z.touched && b.time > z.extremeTime && b.close < z.structLevel && (!m1 || M1SignalOk(z, r)))
         TryEnter(z, r);
     }
   else
     {
      if(b.low  <= z.slDay)  { z.done = true; z.status = "invalidée (stop journalier touché)"; return; }
      if(b.high >= z.tp && !z.touched) { z.done = true; z.status = "objectif atteint sans entrée"; return; }
      if(b.low <= z.zhi + nearTol)
        {
         bool first = !z.touched;
         if(!z.touched || b.low < z.extreme)
           {
            z.extreme     = b.low;
            z.extremeTime = b.time;
            z.structLevel = CapStruct(z.sym, 1, z.extreme, HighestHigh(r, 2, last));
           }
         z.touched = true;
         if(m1 && IsRejectionM1(b, 1))
            z.wick = true;
         z.status  = "dans la zone, attente de cassure " + ZoneTfName(z) + " au-dessus de " + DoubleToString(z.structLevel, SymDigits(z.sym));
         if(z.extreme > z.zhi)
            z.status += " (zone approchée à " + DoubleToString(z.extreme - z.zhi, SymDigits(z.sym)) + " de son bord)";
         if(first || z.armCount == 0)
            RequestArm(z, b.close, z.extreme > z.zhi ? "le prix arrive au bord de la zone (" + DoubleToString(z.extreme - z.zhi, SymDigits(z.sym)) + " au-dessus de la zone)"
                                                     : "le prix est dans la zone");
        }
      if(z.touched && b.time > z.extremeTime && b.close > z.structLevel && (!m1 || M1SignalOk(z, r)))
         TryEnter(z, r);
     }
  }

//+------------------------------------------------------------------+
//| v1.51 : zone CASSURE                                              |
//| Vente : ZONE_HAUT = niveau à casser (sous le prix au moment du    |
//| plan), ZONE_BAS = prix le plus bas où l'on vend encore. Entrée à  |
//| la première clôture M5 (ou M15) entre ZONE_BAS et ZONE_HAUT.      |
//| Achat : ZONE_BAS = niveau à casser (au-dessus du prix), ZONE_HAUT |
//| = prix le plus haut où l'on achète encore.                        |
//+------------------------------------------------------------------+
void TagBreakout(Zone &z)
  {
   if(z.cassure && StringFind(z.status, "CASSURE") != 0)
      z.status = "CASSURE : " + z.status;
  }

void ProcessBreakout(Zone &z, const MqlRates &r[])
  {
   int    dg = SymDigits(z.sym);
   double px = 0, hi = 0, lo = 0;
   if(EntryMode == ENTRY_DIRECT)
     {
      double bid = SymbolInfoDouble(z.sym, SYMBOL_BID);
      double ask = SymbolInfoDouble(z.sym, SYMBOL_ASK);
      if(bid <= 0 || ask <= 0)
         return;
      px = (z.dir == -1) ? bid : ask;
      hi = ask;
      lo = bid;
     }
   else
     {
      if(r[1].time <= z.lastBar)
         return;                    // pas de nouvelle bougie clôturée
      z.lastBar = r[1].time;
      px = r[1].close;
      hi = r[1].high;
      lo = r[1].low;
     }

   if(z.dir == -1)
     {
      if(hi >= z.slDay)            { z.done = true; z.status = "CASSURE : invalidée (stop journalier touché)"; return; }
      if(lo <= z.tp && !z.touched) { z.done = true; z.status = "CASSURE : objectif atteint sans entrée"; return; }
      if(px >= z.zhi)
        {
         z.status = "CASSURE : attente d'une clôture " + ZoneTfName(z) + " sous " + DoubleToString(z.zhi, dg);
         if(px - z.zhi <= ArmBreakoutATR * AtrD1(z.sym))
            RequestArm(z, px, "le prix approche du niveau " + DoubleToString(z.zhi, dg));
         return;
        }
      if(px < z.zlo)
        {
         z.status = "CASSURE : prix trop loin sous " + DoubleToString(z.zlo, dg) + ", attente d'un retour entre " +
                    DoubleToString(z.zlo, dg) + " et " + DoubleToString(z.zhi, dg);
         return;
        }
      if(!z.touched)
        {
         z.touched     = true;
         z.extreme     = HighestHigh(r, 1, 6);   // sommet juste avant la cassure : base du stop
         z.extremeTime = r[1].time;
        }
     }
   else
     {
      if(lo <= z.slDay)            { z.done = true; z.status = "CASSURE : invalidée (stop journalier touché)"; return; }
      if(hi >= z.tp && !z.touched) { z.done = true; z.status = "CASSURE : objectif atteint sans entrée"; return; }
      if(px <= z.zlo)
        {
         z.status = "CASSURE : attente d'une clôture " + ZoneTfName(z) + " au-dessus de " + DoubleToString(z.zlo, dg);
         if(z.zlo - px <= ArmBreakoutATR * AtrD1(z.sym))
            RequestArm(z, px, "le prix approche du niveau " + DoubleToString(z.zlo, dg));
         return;
        }
      if(px > z.zhi)
        {
         z.status = "CASSURE : prix trop loin au-dessus de " + DoubleToString(z.zhi, dg) + ", attente d'un retour entre " +
                    DoubleToString(z.zlo, dg) + " et " + DoubleToString(z.zhi, dg);
         return;
        }
      if(!z.touched)
        {
         z.touched     = true;
         z.extreme     = LowestLow(r, 1, 6);     // creux juste avant la cassure : base du stop
         z.extremeTime = r[1].time;
        }
     }
   TryEnter(z, r);
   TagBreakout(z);
  }

//+------------------------------------------------------------------+
//| v1.54 : ATR D1 d'un symbole (même calcul que AtrM15)              |
//+------------------------------------------------------------------+
double AtrD1(string sym)
  {
   MqlRates d[];
   ArraySetAsSeries(d, true);
   if(CopyRates(sym, PERIOD_D1, 0, 16, d) < 16)
      return 0;
   return AtrM15(d, 14);
  }

// v1.59 : tolérance autour du bord d'une zone de rebond (ZoneNearATR × ATR D1)
double NearZone(string sym)
  {
   if(ZoneNearATR <= 0)
      return 0;
   return ZoneNearATR * AtrD1(sym);
  }

//+------------------------------------------------------------------+
//| v1.54 : volume lisible (3 décimales si le pas de volume < 0,01)   |
//+------------------------------------------------------------------+
string LotStr(string sym, double lots)
  {
   double step = (sym == "") ? 0.01 : SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
   return DoubleToString(lots, (step > 0 && step < 0.01) ? 3 : 2);
  }

//+------------------------------------------------------------------+
//| v1.54 : preuve plafonnée à ConfirmMaxATR × ATR D1 du sommet       |
//+------------------------------------------------------------------+
double CapStruct(string sym, int dir, double extreme, double level)
  {
   if(ConfirmMaxATR <= 0)
      return level;
   double cap = ConfirmMaxATR * AtrD1(sym);
   if(cap <= 0)
      return level;
   int dg = SymDigits(sym);
   if(dir == -1 && extreme - level > cap)
      return NormalizeDouble(extreme - cap, dg);
   if(dir == 1 && level - extreme > cap)
      return NormalizeDouble(extreme + cap, dg);
   return level;
  }

double LowestLow(const MqlRates &r[], int from, int to)
  {
   double v = r[from].low;
   for(int i = from + 1; i <= to && i < ArraySize(r); i++)
      v = MathMin(v, r[i].low);
   return v;
  }

double HighestHigh(const MqlRates &r[], int from, int to)
  {
   double v = r[from].high;
   for(int i = from + 1; i <= to && i < ArraySize(r); i++)
      v = MathMax(v, r[i].high);
   return v;
  }

double AtrM15(const MqlRates &r[], int period)
  {
   double s = 0;
   int n = 0;
   for(int i = 1; i <= period && i + 1 < ArraySize(r); i++)
     {
      double tr = MathMax(r[i].high - r[i].low,
                          MathMax(MathAbs(r[i].high - r[i + 1].close), MathAbs(r[i].low - r[i + 1].close)));
      s += tr;
      n++;
     }
   return n > 0 ? s / n : 0;
  }

int SymDigits(string sym) { return (int)SymbolInfoInteger(sym, SYMBOL_DIGITS); }

//+------------------------------------------------------------------+
//| Contrôles avant entrée                                           |
//+------------------------------------------------------------------+
string BlockReason()
  {
   if(Paused)
      return "EA en pause";
   if(!AllowRealAccount && AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO)
      return "compte réel non autorisé";
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED))
      return "trading algorithmique désactivé dans MT5";
   MqlDateTime t;
   TimeToStruct(CayenneNow(), t);
   if(t.day_of_week == 0 || t.day_of_week == 6)
      return "week-end";
   if(t.day_of_week == 5 && t.hour >= FridayCloseHour)
      return "vendredi soir";
   if(t.hour < EntryStartHour || t.hour >= EntryEndHour)
      return "hors horaires d'entrée";
   datetime now = CayenneNow();
   for(int i = 0; i < ArraySize(newsTimes); i++)
      if(MathAbs((double)(now - newsTimes[i])) <= NewsMinutes * 60)
         return "annonce économique proche";
   if(CountPositions("") >= MaxPositions)
      return "nombre maximum de positions atteint";
   if(LossesToday() >= MaxLossesPerDay)
      return "limite de pertes du jour atteinte";
   return "";
  }

int CountPositions(string sym)
  {
   int c = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong tk = PositionGetTicket(i);
      if(tk == 0 || PositionGetInteger(POSITION_MAGIC) != Magic)
         continue;
      if(sym == "" || PositionGetString(POSITION_SYMBOL) == sym)
         c++;
     }
   return c;
  }

int LossesToday()
  {
   // v1.46 : la journée commence à minuit heure de Cayenne (et non à minuit heure du serveur XM)
   long cay      = (long)TimeGMT() + CayenneUtcOffset * 3600;
   long midGmt   = (cay / 86400) * 86400 - CayenneUtcOffset * 3600;          // minuit Cayenne en GMT
   datetime dayStart = (datetime)(midGmt + ((long)TimeCurrent() - (long)TimeGMT())); // converti en heure serveur
   if(!HistorySelect(dayStart, TimeCurrent() + 60))
      return 0;
   int c = 0;
   for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
     {
      ulong tk = HistoryDealGetTicket(i);
      if(tk == 0 || HistoryDealGetInteger(tk, DEAL_MAGIC) != Magic)
         continue;
      if(HistoryDealGetInteger(tk, DEAL_ENTRY) != DEAL_ENTRY_OUT)
         continue;
      double p = HistoryDealGetDouble(tk, DEAL_PROFIT) + HistoryDealGetDouble(tk, DEAL_SWAP) + HistoryDealGetDouble(tk, DEAL_COMMISSION);
      if(p < 0)
         c++;
     }
   return c;
  }

//+------------------------------------------------------------------+
//| Taille de position selon le risque                               |
//+------------------------------------------------------------------+
string lotNote = "";   // explique une réduction du volume (marge insuffisante)
string lotDiag = "";   // v1.55 : chiffres du dernier refus « lot minimum »
const string EA_VERSION = "1.61-M1";

// Coup du mois : clé du mois en cours (heure de Cayenne), ex. 202611
string CoupMonth()
  {
   MqlDateTime t;
   TimeToStruct(CayenneNow(), t);
   return StringFormat("%04d%02d", t.year, t.mon);
  }
bool CoupUsedThisMonth() { return GlobalVariableCheck("PE_COUP_" + CoupMonth()); }

double LotsForRisk(string sym, double slDistance, int dir, double riskPct = -1, bool allMargin = false)
  {
   if(riskPct <= 0)
      riskPct = RiskPercent;
   double tickSize  = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   double tickValue = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
   double vMin      = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
   double vMax      = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
   double vStep     = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
   lotNote = "";
   lotDiag = "";
   if(tickSize <= 0 || tickValue <= 0 || vStep <= 0 || slDistance <= 0)
     {
      // v1.55 : donnée XM illisible (souvent passagère, pendant une annonce) : la zone reste active
      lotNote = StringFormat("données XM illisibles pour le calcul du lot (tick %g / valeur %g / pas %g / stop %g)",
                             tickSize, tickValue, vStep, slDistance);
      return 0;
     }
   double riskMoney   = AccountInfoDouble(ACCOUNT_BALANCE) * riskPct / 100.0;
   double lossPerLot  = slDistance / tickSize * tickValue;
   double lots        = MathFloor(riskMoney / lossPerLot / vStep) * vStep;
   if(lots < vMin)
     {
      // Le lot minimum dépasse le risque voulu : on refuse s'il le dépasse de plus de 50 %
      if(vMin * lossPerLot > riskMoney * 1.5)
        {
         lotDiag = "lot minimum " + LotStr(sym, vMin) + " = " + DoubleToString(vMin * lossPerLot, 2) +
                   " de risque pour " + DoubleToString(riskMoney, 2) + " autorisés, " +
                   DoubleToString(riskMoney * 1.5, 2) + " avec la tolérance de 50 %";
         return 0;
        }
      lots = vMin;
     }
   lots = MathMin(lots, vMax);

   // Plafond de marge : la position ne doit pas prendre plus que sa part de la marge libre
   // (marge libre × 90 % ÷ nombre de places encore libres), sinon le broker refuse (« not enough money »)
   double price = (dir == 1) ? SymbolInfoDouble(sym, SYMBOL_ASK) : SymbolInfoDouble(sym, SYMBOL_BID);
   double marginPerLot = 0;
   if(OrderCalcMargin(dir == 1 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, sym, 1.0, price, marginPerLot) && marginPerLot > 0)
     {
      int    slots  = allMargin ? 1 : MathMax(1, MaxPositions - CountPositions(""));
      double budget = AccountInfoDouble(ACCOUNT_MARGIN_FREE) * 0.9 / slots;
      double maxLots = MathFloor(budget / marginPerLot / vStep) * vStep;
      if(lots > maxLots)
        {
         if(maxLots < vMin)
           {
            lotNote = "marge insuffisante même pour le lot minimum";
            return 0;
           }
         lotNote = "volume réduit de " + LotStr(sym, lots) + " à " + LotStr(sym, maxLots) + " lot (marge du compte)";
         lots = maxLots;
        }
     }
   return lots;
  }

//+------------------------------------------------------------------+
//| Entrée au marché                                                 |
//+------------------------------------------------------------------+
void TryEnter(Zone &z, const MqlRates &r[])
  {
   string why = BlockReason();
   if(why != "")
     {
      z.status = "signal " + ZoneTfName(z) + " ignoré : " + why;
      return;
     }
   if(z.reserve)
     {
      if(!CanReachGain(z))
         z.status = StringFormat("signal ignoré : gain maximal %.0f %s avec la marge du compte, sous le minimum de %.0f : le marché laisse sa place",
                                 z.gainMax, AccountInfoString(ACCOUNT_CURRENCY), MinGainMoney);
      else
         z.status = StringFormat("signal ignoré : marché en réserve (seuls les %d premiers marchés actifs du plan entrent)", PriorityZones);
      return;
     }
   string idx = IndexBlock(z.sym);     // v1.57 : indices US avant l'ouverture de Wall Street
   if(idx != "")
     {
      z.status = "signal ignoré : " + idx;
      return;
     }
   if(CountPositions(z.sym) > 0)
     {
      z.status = "signal ignoré : position déjà ouverte sur ce symbole";
      return;
     }
   // v1.51 : zone CASSURE : on n'entre que si le prix est encore entre ZONE_BAS et ZONE_HAUT
   if(z.cassure)
     {
      double pNow = (z.dir == -1) ? SymbolInfoDouble(z.sym, SYMBOL_BID) : SymbolInfoDouble(z.sym, SYMBOL_ASK);
      if(pNow < z.zlo || pNow > z.zhi)
        {
         z.status = "signal ignoré : prix sorti de la zone de cassure " + DoubleToString(z.zlo, SymDigits(z.sym)) +
                    "–" + DoubleToString(z.zhi, SymDigits(z.sym));
         return;
        }
     }
   // v1.48 : le marché du jour doit aller dans le sens du trade (le plan date de 9h, le marché a pu se retourner)
   if(DayFilter)
     {
      double dayOpen = iOpen(z.sym, PERIOD_D1, 0);
      double bNow = SymbolInfoDouble(z.sym, SYMBOL_BID);
      double aNow = SymbolInfoDouble(z.sym, SYMBOL_ASK);
      if(dayOpen > 0 && z.dir == -1 && bNow > dayOpen)
        {
         z.status = "signal ignoré : le marché monte aujourd'hui (au-dessus de l'ouverture du jour " +
                    DoubleToString(dayOpen, SymDigits(z.sym)) + "), pas de vente";
         return;
        }
      if(dayOpen > 0 && z.dir == 1 && aNow < dayOpen)
        {
         z.status = "signal ignoré : le marché baisse aujourd'hui (sous l'ouverture du jour " +
                    DoubleToString(dayOpen, SymDigits(z.sym)) + "), pas d'achat";
         return;
        }
     }
   // v1.44 : pas d'entrée si le prix a déjà dépassé le TP1 (le stop passerait au prix d'entrée aussitôt)
   double bidNow = SymbolInfoDouble(z.sym, SYMBOL_BID);
   double askNow = SymbolInfoDouble(z.sym, SYMBOL_ASK);
   if(z.tp1 > 0 && ((z.dir == -1 && bidNow <= z.tp1) || (z.dir == 1 && askNow >= z.tp1)))
     {
      z.status = "signal ignoré : prix déjà au-delà du TP1 " + DoubleToString(z.tp1, SymDigits(z.sym));
      return;
     }

   int    dg     = SymDigits(z.sym);
   double point  = SymbolInfoDouble(z.sym, SYMBOL_POINT);
   double bid    = SymbolInfoDouble(z.sym, SYMBOL_BID);
   double ask    = SymbolInfoDouble(z.sym, SYMBOL_ASK);
   double spread = ask - bid;
   double buf    = MathMax(2 * spread, 0.15 * AtrM15(r, 14));
   double minStop = (double)SymbolInfoInteger(z.sym, SYMBOL_TRADE_STOPS_LEVEL) * point;

   // Stop minimum : une fraction du mouvement moyen d'une journée (ATR D1), propre à chaque symbole
   double atrD1 = 0;
   MqlRates d[];
   ArraySetAsSeries(d, true);
   if(CopyRates(z.sym, PERIOD_D1, 0, 16, d) >= 16)
      atrD1 = AtrM15(d, 14);            // même calcul d'ATR, appliqué aux bougies journalières
   double minDist = MinStopATR * atrD1;

   double price, sl, tp = z.tp;
   if(z.dir == -1)
     {
      price = bid;
      sl    = z.extreme + buf;
      if(sl - price < minDist)
         sl = price + minDist;         // pas de stop plus serré que le minimum
      if(sl >= z.slDay || EntryMode == ENTRY_DIRECT || IsDirectZone(z))
         sl = z.slDay;                 // jamais plus loin que le stop du plan ; entrée directe : stop du plan
      if(sl - price < minStop || price - tp <= 0)
        {
         z.status = "signal ignoré : stop ou objectif trop proche";
         return;
        }
     }
   else
     {
      price = ask;
      sl    = z.extreme - buf;
      if(price - sl < minDist)
         sl = price - minDist;         // pas de stop plus serré que le minimum
      if(sl <= z.slDay || EntryMode == ENTRY_DIRECT || IsDirectZone(z))
         sl = z.slDay;                 // jamais plus loin que le stop du plan ; entrée directe : stop du plan
      if(price - sl < minStop || tp - price <= 0)
        {
         z.status = "signal ignoré : stop ou objectif trop proche";
         return;
        }
     }

   double risk = MathAbs(price - sl);
   double rr   = MathAbs(tp - price) / risk;
   if(rr < MinRR)
     {
      z.status = "signal ignoré : ratio " + DoubleToString(rr, 2) + " trop faible, attente d'un meilleur point";
      return;
     }

   // v1.45 : coup du mois = risque CoupRiskPercent, toute la marge libre, une seule fois par mois
   // v1.59 : la ligne CASSURE du marché du coup, si elle entre la première, devient le coup
   bool isCoup = IsCoupZone(z);
   double lots = isCoup ? LotsForRisk(z.sym, risk, z.dir, CoupRiskPercent, true)
                        : LotsForRisk(z.sym, risk, z.dir);
   if(lots <= 0)
     {
      if(lotNote != "")
        {
         z.status = "signal ignoré : " + lotNote;   // la marge peut se libérer plus tard : la zone reste active
         return;
        }
      z.status = "signal ignoré : le lot minimum dépasse le risque autorisé" + (lotDiag != "" ? " (" + lotDiag + ")" : "");
      z.done = true;
      return;
     }

   // Gain minimum visé au TP, en devise du compte
   double tickSize  = SymbolInfoDouble(z.sym, SYMBOL_TRADE_TICK_SIZE);
   double tickValue = SymbolInfoDouble(z.sym, SYMBOL_TRADE_TICK_VALUE);
   double gainMoney = (tickSize > 0) ? MathAbs(tp - price) / tickSize * tickValue * lots : 0;
   if(MinGainMoney > 0 && gainMoney < MinGainMoney)
     {
      z.status = StringFormat("signal ignoré : gain visé %.0f %s, sous le minimum de %.0f",
                              gainMoney, AccountInfoString(ACCOUNT_CURRENCY), MinGainMoney);
      return;
     }

   // v1.49 : feu vert de Claude ; v1.56 : un feu vert anticipé encore valable vaut GO
   bool armed = (z.armState == 2 && TimeLocal() <= z.armUntil);
   if(UseConfirm() && z.reqState != 2 && !armed)
     {
      if(z.armState == 1 && z.reqState == 0)
        {
         // v1.56 : le feu vert anticipé n'a pas encore de réponse : il devient la demande d'entrée
         double riskMoneyA = (tickSize > 0) ? risk / tickSize * tickValue * lots : 0;
         z.reqId    = z.armId;
         z.reqTime  = TimeLocal();
         z.reqState = 1;
         z.reqCount++;
         z.armState = 0;
         QueueFire(StringFormat("SIGNAL %s pour la demande n°%I64d (feu vert anticipé encore sans réponse) : %s %s %s lot au prix %s, "
                                "SL %s, TP %s, ratio %.2f, risque %.0f %s. Elle vaut maintenant demande d'entrée : GO = entrée immédiate, "
                                "NON = zone refusée. Sans réponse en %d min : pas d'entrée.\n",
                                ZoneTfName(z), z.reqId, z.sym, z.dir == -1 ? "VENTE" : "ACHAT", LotStr(z.sym, lots),
                                DoubleToString(price, dg), DoubleToString(sl, dg), DoubleToString(tp, dg), rr, riskMoneyA,
                                AccountInfoString(ACCOUNT_CURRENCY), ConfirmTimeoutMin));
         urgentFire = true;
         pushNeeded = true;
         z.status = StringFormat("signal %s : attente du feu vert de Claude (demande n°%I64d)", ZoneTfName(z), z.reqId);
         return;
        }
      if(z.reqState == 1)
        {
         z.status = StringFormat("signal %s : attente du feu vert de Claude (demande n°%I64d)", ZoneTfName(z), z.reqId);
         return;
        }
      if(z.reqCount >= ConfirmMaxAsk)
        {
         z.status = StringFormat("signal ignoré : déjà %d demandes de feu vert aujourd'hui pour cette zone", z.reqCount);
         return;
        }
      reqSeq++;
      z.reqId    = (long)TimeGMT() * 10 + (reqSeq % 10);
      z.reqTime  = TimeLocal();
      z.reqState = 1;
      z.reqCount++;
      double riskMoney = (tickSize > 0) ? risk / tickSize * tickValue * lots : 0;
      string kind = z.cassure ? "SUR CASSURE" : (IsDirectZone(z) ? "SUR REBOND (entrée directe au bord de la zone, sans preuve M1 ni M5 : c'est voulu)" : "SUR REBOND");
      if(isCoup)
         kind += " (COUP DU MOIS)";
      QueueFire(StringFormat("DEMANDE D'ENTRÉE n°%I64d : %s %s %s %s lot au prix %s, SL %s, TP %s, ratio %.2f, risque %.0f %s "
                             "(zone %s–%s). Réponds dans " + ActionsFileName() + " par une ligne <id>;GO;%I64d;0;raison ou <id>;NON;%I64d;0;raison. "
                             "Sans réponse en %d min : pas d'entrée.\n",
                             z.reqId, z.sym, z.dir == -1 ? "VENTE" : "ACHAT", kind,
                             LotStr(z.sym, lots), DoubleToString(price, dg),
                             DoubleToString(sl, dg), DoubleToString(tp, dg), rr, riskMoney, AccountInfoString(ACCOUNT_CURRENCY),
                             DoubleToString(z.zlo, dg), DoubleToString(z.zhi, dg), z.reqId, z.reqId, ConfirmTimeoutMin));
      urgentFire = true;
      pushNeeded = true;
      z.status = StringFormat("signal %s : feu vert demandé à Claude (demande n°%I64d)", ZoneTfName(z), z.reqId);
      return;
     }

   sl = NormalizeDouble(sl, dg);
   tp = NormalizeDouble(tp, dg);
   string comment = isCoup ? "COUP:" + CoupMonth() : "AI:" + DoubleToString(z.tp1, dg);

   trade.SetTypeFillingBySymbol(z.sym);
   bool ok = (z.dir == -1) ? trade.Sell(lots, z.sym, 0, sl, tp, comment)
                           : trade.Buy(lots, z.sym, 0, sl, tp, comment);
   if(ok && (trade.ResultRetcode() == TRADE_RETCODE_DONE || trade.ResultRetcode() == TRADE_RETCODE_PLACED))
     {
      z.done   = true;
      z.reqState = 0;
      long armedId = armed ? z.armId : 0;
      z.armState = 0;
      // Mémorise le risque initial (distance entrée → SL) pour la sortie quand l'élan s'essouffle
      GlobalVariableSet("PE_R_" + IntegerToString((long)trade.ResultOrder()), MathAbs(trade.ResultPrice() - sl));
      // v1.61 : retient qu'il s'agit d'une cassure (verrou et suivi plus serrés que ceux des rebonds)
      if(z.cassure)
         GlobalVariableSet("PE_C_" + IntegerToString((long)trade.ResultOrder()), 1);
      z.status = StringFormat("ENTRÉE %s %s lot à %s, SL %s, TP %s (ratio %.2f)",
                              z.dir == -1 ? "vente" : "achat", LotStr(z.sym, lots),
                              DoubleToString(trade.ResultPrice(), dg),
                              DoubleToString(sl, dg), DoubleToString(tp, dg), rr);
      if(lotNote != "")
         z.status += " — " + lotNote;
      if(armedId != 0)
         z.status += StringFormat(" — feu vert anticipé n°%I64d", armedId);
      // v1.51 : une seule entrée par marché et par jour : l'autre zone du même marché est annulée
      for(int s = 0; s < ArraySize(zones); s++)
         if(zones[s].sym == z.sym && !zones[s].done && ZoneKey(zones[s]) != ZoneKey(z))
           {
            zones[s].done   = true;
            zones[s].status = "annulée : l'autre zone de ce marché vient d'entrer";
           }
      if(isCoup)
        {
         string g = "PE_CG_" + CoupMonth() + "_";
         GlobalVariableSet("PE_COUP_" + CoupMonth(), (double)TimeCurrent());
         GlobalVariableSet(g + "D", MathAbs(trade.ResultPrice() - sl));
         GlobalVariableSet(g + "E1", trade.ResultPrice());
         GlobalVariableSet(g + "L1", lots);
         GlobalVariableSet(g + "N", 0);
         GlobalVariableSet(g + "DIR", z.dir);
         z.status = "COUP DU MOIS : " + z.status;
         QueueFire(StringFormat("COUP DU MOIS lancé sur %s : %s %.2f lot à %s, SL %s, TP %s, risque %.0f %% du solde. "
                                "L'EA ajoutera jusqu'à %d positions (pyramide) tous les %.1f R en sens favorable.\n",
                                z.sym, z.dir == -1 ? "vente" : "achat", lots, DoubleToString(trade.ResultPrice(), dg),
                                DoubleToString(sl, dg), DoubleToString(tp, dg), CoupRiskPercent, CoupMaxAdds, CoupAddStepR));
        }
      Print(z.sym, " : ", z.status);
     }
   else
     {
      z.status = "ordre refusé : " + trade.ResultRetcodeDescription();
      Print(z.sym, " : ", z.status);
     }
  }

//+------------------------------------------------------------------+
//| v1.55 : seuils du verrou pour une position, en devise du compte.  |
//| En fois le risque du trade (LockTriggerR / LockKeepR) si le risque|
//| initial est connu, sinon les montants fixes (LockTriggerMoney /   |
//| LockKeepMoney). Laisse la position sélectionnée.                  |
//+------------------------------------------------------------------+
// v1.61 : la position vient-elle d'une zone de rebond ? (les cassures sont marquées PE_C_<ticket> à l'entrée)
bool IsReboundPos(ulong tk) { return !GlobalVariableCheck("PE_C_" + IntegerToString((long)tk)); }

// v1.61 : verrou en fois le risque, selon le type de trade
double LockTrig(ulong tk) { return (RebLockTriggerR > 0 && IsReboundPos(tk)) ? RebLockTriggerR : LockTriggerR; }
double LockKeep(ulong tk) { return (RebLockTriggerR > 0 && IsReboundPos(tk)) ? RebLockKeepR : LockKeepR; }

bool LockLevels(ulong tk, double &trig, double &keep)
  {
   trig = 0;
   keep = 0;
   double lockT = LockTrig(tk), lockK = LockKeep(tk);
   if(!PositionSelectByTicket(tk))
      return false;
   if(lockT > 0 && lockK > 0 && lockK < lockT)
     {
      string sym     = PositionGetString(POSITION_SYMBOL);
      bool   buy     = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
      double open    = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl      = PositionGetDouble(POSITION_SL);
      double vol     = PositionGetDouble(POSITION_VOLUME);
      double tickSz  = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
      double tickVal = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
      string gv      = "PE_R_" + IntegerToString((long)tk);
      double risk    = GlobalVariableCheck(gv) ? GlobalVariableGet(gv) : 0;
      if(risk <= 0 && sl > 0 && (buy ? sl < open : sl > open))
         risk = MathAbs(open - sl);
      if(risk > 0 && tickSz > 0 && tickVal > 0 && vol > 0)
        {
         double riskMoney = risk / tickSz * tickVal * vol;
         trig = lockT * riskMoney;
         keep = lockK * riskMoney;
         return true;
        }
     }
   if(LockTriggerMoney > 0 && LockKeepMoney > 0 && LockKeepMoney < LockTriggerMoney)
     {
      trig = LockTriggerMoney;
      keep = LockKeepMoney;
      return true;
     }
   return false;
  }

string LockSetting()
  {
   string money = (LockTriggerMoney > 0 && LockKeepMoney > 0) ? D(LockTriggerMoney, 0) + "/" + D(LockKeepMoney, 0) : "";
   if(RebLockTriggerR > 0)
      return "rebonds " + D(RebLockTriggerR, 2) + "R/" + D(RebLockKeepR, 2) + "R, cassures " + D(LockTriggerR, 2) + "R/" + D(LockKeepR, 2) + "R" +
             (money != "" ? " (sinon " + money + ")" : "");
   if(LockTriggerR > 0 && LockKeepR > 0)
      return D(LockTriggerR, 2) + "R/" + D(LockKeepR, 2) + "R" + (money != "" ? " (sinon " + money + ")" : "");
   return money != "" ? money : "désactivé";
  }

//+------------------------------------------------------------------+
//| Gain verrouillé : quand le gain latent atteint le seuil du verrou |
//| (LockLevels), le SL passe au prix qui garantit le gain prévu. Il  |
//| ne fait que se resserrer ; le suivi H1 ou Claude peuvent ensuite  |
//| le monter plus.                                                   |
//+------------------------------------------------------------------+
void LockProfit(ulong tk)
  {
   double trig, keepMoney;
   if(!LockLevels(tk, trig, keepMoney))
      return;
   double profit = PositionGetDouble(POSITION_PROFIT);
   if(profit < trig)
      return;
   string sym     = PositionGetString(POSITION_SYMBOL);
   long   type    = PositionGetInteger(POSITION_TYPE);
   double open    = PositionGetDouble(POSITION_PRICE_OPEN);
   double sl      = PositionGetDouble(POSITION_SL);
   double tp      = PositionGetDouble(POSITION_TP);
   double vol     = PositionGetDouble(POSITION_VOLUME);
   int    dg      = SymDigits(sym);
   double point   = SymbolInfoDouble(sym, SYMBOL_POINT);
   double bid     = SymbolInfoDouble(sym, SYMBOL_BID);
   double ask     = SymbolInfoDouble(sym, SYMBOL_ASK);
   double tickSz  = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   double tickVal = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
   double minStop = (double)SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL) * point;
   if(tickSz <= 0 || tickVal <= 0 || vol <= 0)
     {
      lockStatus = StringFormat("%s : gain de %.0f atteint mais verrouillage impossible : valeur du tick illisible (%g / %g)",
                                sym, profit, tickVal, tickSz);
      return;
     }
   double moneyPerUnit = tickVal / tickSz * vol;          // gain en devise du compte pour 1 unité de prix
   double dist  = keepMoney / moneyPerUnit;               // distance au prix d'entrée qui garantit le gain
   bool   buy   = (type == POSITION_TYPE_BUY);
   long   lvl   = SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL);
   // v1.52 : le SL le plus proche du prix que XM accepte (niveau des stops + 2 points de sécurité)
   double edge  = buy ? bid - minStop - 2 * point : ask + minStop + 2 * point;
   double newSl = buy ? open + dist : open - dist;
   bool   reduced = buy ? (newSl > edge) : (newSl < edge);
   if(reduced)
      newSl = edge;                                       // trop près du prix : au plus près autorisé
   newSl = NormalizeDouble(newSl, dg);
   // Il ne fait que se resserrer (SL déjà mieux placé, par le suivi ou par Claude : rien à faire)
   if(sl > 0 && (buy ? newSl <= sl + point : newSl >= sl - point))
      return;
   // Le SL doit garantir un gain : au-delà du prix d'entrée
   if(buy ? newSl <= open : newSl >= open)
     {
      lockStatus = StringFormat("%s : gain de %.0f atteint mais verrouillage impossible, le niveau des stops XM (%d points) "
                                "oblige à poser le SL au-delà du prix d'entrée", sym, profit, (int)lvl);
      return;
     }
   double keep = MathAbs(newSl - open) * moneyPerUnit;
   if(trade.PositionModify(tk, newSl, tp))
     {
      lockStatus = StringFormat("%s : gain de %.0f atteint (seuil %.0f), SL à %s, gain garanti +%.0f", sym, profit,
                                trig, DoubleToString(newSl, dg), keep);
      if(reduced)
         lockStatus += StringFormat(" (réduit : niveau des stops XM %d points)", (int)lvl);
      Print(lockStatus);
      pushNeeded = true;
     }
   else
     {
      lockStatus = StringFormat("%s : gain de %.0f atteint mais SL %s refusé par XM : %s (niveau des stops %d points)",
                                sym, profit, DoubleToString(newSl, dg), trade.ResultRetcodeDescription(), (int)lvl);
      Print(lockStatus);
     }
  }

//+------------------------------------------------------------------+
//| Sortie quand l'élan s'essouffle                                  |
//| Dès que le gain atteint TrailStartR × risque, le SL suit le plus  |
//| bas (achat) / plus haut (vente) des TrailBarsH1 dernières bougies |
//| H1 fermées. Il ne fait que se resserrer.                          |
//+------------------------------------------------------------------+
void TrailPosition(ulong tk)
  {
   if(!TrailEnabled || !PositionSelectByTicket(tk))
      return;
   string sym    = PositionGetString(POSITION_SYMBOL);
   long   type   = PositionGetInteger(POSITION_TYPE);
   double open   = PositionGetDouble(POSITION_PRICE_OPEN);
   double sl     = PositionGetDouble(POSITION_SL);
   double tp     = PositionGetDouble(POSITION_TP);
   int    dg     = SymDigits(sym);
   double point  = SymbolInfoDouble(sym, SYMBOL_POINT);
   double bid    = SymbolInfoDouble(sym, SYMBOL_BID);
   double ask    = SymbolInfoDouble(sym, SYMBOL_ASK);
   double spread = ask - bid;
   double minStop = (double)SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL) * point;
   if(bid <= 0 || ask <= 0)
      return;

   // Risque initial : mémorisé à l'entrée, sinon déduit du SL encore du côté perdant
   string gv   = "PE_R_" + IntegerToString((long)tk);
   double risk = GlobalVariableCheck(gv) ? GlobalVariableGet(gv) : 0;
   if(risk <= 0)
     {
      if(type == POSITION_TYPE_BUY && sl > 0 && sl < open)
         risk = open - sl;
      if(type == POSITION_TYPE_SELL && sl > open)
         risk = sl - open;
      if(risk > 0)
         GlobalVariableSet(gv, risk);
     }
   bool locked = (type == POSITION_TYPE_BUY) ? (sl >= open) : (sl > 0 && sl <= open);
   if(risk <= 0 && !locked)
      return;
   double gain = (type == POSITION_TYPE_BUY) ? bid - open : open - ask;
   // v1.61 : un rebond laisse courir : le suivi attend RebTrailStartR, même si l'objectif 1 a déjà mis le SL au
   // prix d'entrée ; une fois le verrou du rebond posé (gain garanti), le suivi continue
   if(IsReboundPos(tk) && RebTrailStartR > 0 && risk > 0)
     {
      double kept = (type == POSITION_TYPE_BUY) ? sl - open : open - sl;
      bool   lockDone = (sl > 0 && RebLockKeepR > 0 && kept >= 0.9 * RebLockKeepR * risk);
      if(!lockDone && gain < RebTrailStartR * risk)
         return;
     }
   else
      if(!locked && gain < TrailStartR * risk)
         return;

   int n = MathMax(1, TrailBarsH1);
   double newSl;
   if(type == POSITION_TYPE_BUY)
     {
      double lo = iLow(sym, PERIOD_H1, 1);
      for(int k = 2; k <= n; k++)
         lo = MathMin(lo, iLow(sym, PERIOD_H1, k));
      if(lo <= 0)
         return;
      newSl = NormalizeDouble(lo - spread, dg);
      if(newSl <= sl + point || newSl >= bid - minStop)
         return;
     }
   else
     {
      double hi = iHigh(sym, PERIOD_H1, 1);
      for(int k = 2; k <= n; k++)
         hi = MathMax(hi, iHigh(sym, PERIOD_H1, k));
      if(hi <= 0)
         return;
      newSl = NormalizeDouble(hi + 2 * spread, dg);   // le SL d'une vente se déclenche sur l'Ask
      if((sl > 0 && newSl >= sl - point) || newSl <= ask + minStop)
         return;
     }
   if(trade.PositionModify(tk, newSl, tp))
     {
      Print(sym, " : élan qui s'essouffle, SL resserré à ", DoubleToString(newSl, dg));
      pushNeeded = true;
     }
  }

//+------------------------------------------------------------------+
//| Ordres de Claude : actions.csv (branche main)                     |
//|   #date;AAAA-MM-JJ                                                |
//|   ID;CLOSE|SL|TP;TICKET;VALEUR;RAISON                             |
//| Seules les actions du jour sont lues, chaque ID une seule fois.   |
//| Un SL ne peut que se resserrer (jamais élargir le risque).        |
//+------------------------------------------------------------------+
void PollActions()
  {
   if(!ActionsEnabled)
      return;
   char   post[], result[];
   string headers;
   string url = ActionsURL + "?t=" + IntegerToString((long)TimeGMT());
   string req = (GitHubToken != "") ? "Authorization: token " + GitHubToken + "\r\n" : "";
   ResetLastError();
   int code = WebRequest("GET", url, req, 10000, post, result, headers);
   if(code != 200)
      return;                           // pas de fichier = aucun ordre
   string text = CharArrayToString(result, 0, WHOLE_ARRAY, CP_UTF8);
   StringReplace(text, "\r", "");
   string lines[];
   int n = StringSplit(text, '\n', lines);
   string fileDate = "";
   for(int i = 0; i < n; i++)
     {
      string line = lines[i];
      StringTrimLeft(line);
      StringTrimRight(line);
      if(line == "")
         continue;
      string f[];
      int k = StringSplit(line, ';', f);
      if(k >= 2 && f[0] == "#date")
        {
         fileDate = f[1];
         continue;
        }
      if(StringGetCharacter(line, 0) == '#' || k < 4)
         continue;
      if(fileDate != TodayCayenne())
         return;                        // ordres d'un autre jour : ignorés
      string id = f[0];
      string gv = "PE_A_" + id;
      if(GlobalVariableCheck(gv))
         continue;                      // déjà exécuté
      GlobalVariableSet(gv, (double)TimeCurrent());
      string why = (k >= 5) ? f[4] : "";
      actionStatus = ExecuteAction(f[1], (ulong)StringToInteger(f[2]), StringToDouble(f[3]), why);
      Print("Ordre de Claude ", id, " : ", actionStatus);
      pushNeeded = true;
     }
  }

string ExecuteAction(const string act, ulong tk, double val, const string why)
  {
   if(act == "GO" || act == "NON")
      return HandleConfirm(act, (long)tk, why);
   if(!PositionSelectByTicket(tk))
      return act + " " + IntegerToString((long)tk) + " ignoré : position introuvable (déjà fermée ?)";
   string sym    = PositionGetString(POSITION_SYMBOL);
   long   type   = PositionGetInteger(POSITION_TYPE);
   double sl     = PositionGetDouble(POSITION_SL);
   double tp     = PositionGetDouble(POSITION_TP);
   int    dg     = SymDigits(sym);
   double point  = SymbolInfoDouble(sym, SYMBOL_POINT);
   double bid    = SymbolInfoDouble(sym, SYMBOL_BID);
   double ask    = SymbolInfoDouble(sym, SYMBOL_ASK);
   double minStop = (double)SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL) * point;
   double v      = NormalizeDouble(val, dg);

   if(act == "CLOSE")
     {
      trade.SetTypeFillingBySymbol(sym);
      if(trade.PositionClose(tk))
         return "position " + sym + " fermée (" + why + ")";
      return "fermeture de " + sym + " refusée : " + trade.ResultRetcodeDescription();
     }
   if(act == "SL")
     {
      bool tighter = (type == POSITION_TYPE_BUY) ? (sl == 0 || v > sl) : (sl == 0 || v < sl);
      bool valid   = (type == POSITION_TYPE_BUY) ? (v < bid - minStop) : (v > ask + minStop);
      if(!tighter)
         return "SL de " + sym + " ignoré : un ordre de Claude ne peut que resserrer le stop";
      if(!valid)
         return "SL de " + sym + " ignoré : trop près du prix ou du mauvais côté";
      if(trade.PositionModify(tk, v, tp))
         return "SL de " + sym + " déplacé à " + DoubleToString(v, dg) + " (" + why + ")";
      return "SL de " + sym + " refusé : " + trade.ResultRetcodeDescription();
     }
   if(act == "TP")
     {
      bool valid = (type == POSITION_TYPE_BUY) ? (v > ask + minStop) : (v < bid - minStop);
      if(!valid)
         return "TP de " + sym + " ignoré : du mauvais côté du prix";
      if(trade.PositionModify(tk, sl, v))
         return "TP de " + sym + " déplacé à " + DoubleToString(v, dg) + " (" + why + ")";
      return "TP de " + sym + " refusé : " + trade.ResultRetcodeDescription();
     }
   return "ordre inconnu : " + act;
  }

//+------------------------------------------------------------------+
//| Réveil de Claude : l'EA appelle la routine par API quand il se    |
//| passe quelque chose sur un trade ouvert.                          |
//+------------------------------------------------------------------+
bool Once(const string key)
  {
   // Vrai la première fois seulement (mémorisé dans les variables globales du terminal)
   if(GlobalVariableCheck(key))
      return false;
   GlobalVariableSet(key, (double)TimeCurrent());
   return true;
  }

void CheckEvents()
  {
   if(!RoutineEnabled || RoutineURL == "" || RoutineToken == "")
      return;
   string   msg = "";
   datetime now = CayenneNow();
   MqlDateTime t;
   TimeToStruct(now, t);
   string today = TodayCayenne();

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong tk = PositionGetTicket(i);
      if(tk == 0)
         continue;
      string sym   = PositionGetString(POSITION_SYMBOL);
      long   type  = PositionGetInteger(POSITION_TYPE);
      double open  = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl    = PositionGetDouble(POSITION_SL);
      double pl    = PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
      double bid   = SymbolInfoDouble(sym, SYMBOL_BID);
      double ask   = SymbolInfoDouble(sym, SYMBOL_ASK);
      int    dg    = SymDigits(sym);
      bool   buy   = (type == POSITION_TYPE_BUY);
      double price = buy ? bid : ask;
      datetime opened = (datetime)PositionGetInteger(POSITION_TIME);
      string p     = "PE_F_" + IntegerToString((long)tk) + "_";
      string head  = sym + " (ticket " + IntegerToString((long)tk) + ", " + (buy ? "achat" : "vente") + " à " +
                     DoubleToString(open, dg) + ", prix " + DoubleToString(price, dg) + ", P/L " + DoubleToString(pl, 2) + ") : ";

      // 1. Nouvelle position
      if(Once(p + "open"))
         msg += head + "nouvelle position ouverte.\n";

      // Risque initial
      string gv   = "PE_R_" + IntegerToString((long)tk);
      double risk = GlobalVariableCheck(gv) ? GlobalVariableGet(gv) : 0;
      if(risk <= 0 && sl > 0 && ((buy && sl < open) || (!buy && sl > open)))
         risk = MathAbs(open - sl);
      bool   locked = (sl > 0) && (buy ? sl >= open : sl <= open);
      double gain   = buy ? bid - open : open - ask;

      // 2. Paliers de gain
      if(risk > 0)
        {
         if(gain >= 0.5 * risk && Once(p + "r05"))
            msg += head + "le gain atteint 0,5 fois le risque.\n";
         if(gain >= 1.0 * risk && Once(p + "r1"))
            msg += head + "le gain atteint 1 fois le risque.\n";
         if(gain >= 2.0 * risk && Once(p + "r2"))
            msg += head + "le gain atteint 2 fois le risque.\n";
        }

      // 2 bis. Gain verrouillé : Claude décide s'il faut laisser monter (TP plus loin) ou encaisser
      double lkT = 0, lkK = 0;
      if(LockLevels(tk, lkT, lkK) && PositionGetDouble(POSITION_PROFIT) >= lkT && Once(p + "lock"))
         msg += head + "gain de " + DoubleToString(lkT, 0) + " atteint, " +
                (StringFind(lockStatus, sym + " :") == 0 ? "verrouillage : " + lockStatus
                 : "l'EA essaie de verrouiller +" + DoubleToString(lkK, 0) + " (vérifie le champ verrou= de xm.csv)") +
                " : décide s'il faut laisser monter (TP plus loin) ou encaisser.\n";

      // 3 a. Mi-chemin vers le SL (v1.44) : réveil assez tôt pour couper ou resserrer
      if(risk > 0 && sl > 0 && !locked && MathAbs(price - sl) < 0.5 * risk && Once(p + "halfsl"))
         msg += head + "le prix a fait la moitié du chemin vers le stop " + DoubleToString(sl, dg) +
                " : décide s'il faut couper, resserrer ou garder.\n";

      // 3 b. Prix proche du SL (moins de 20 % de la distance de départ)
      if(risk > 0 && sl > 0 && !locked && MathAbs(price - sl) < 0.2 * risk && Once(p + "nearsl"))
         msg += head + "le prix est à moins de 20 % du stop " + DoubleToString(sl, dg) + ".\n";

      // 3 c. v1.50 : mouvement brutal contre la position (au plus une fois par heure et par position)
      if(FastMoveAlert && FastMoveATR > 0)
        {
         MqlRates dr[];
         ArraySetAsSeries(dr, true);
         double atrD = (CopyRates(sym, PERIOD_D1, 0, 16, dr) >= 16) ? AtrM15(dr, 14) : 0;
         int nb = MathMax(1, FastMoveMinutes / 5) + 1;          // bougies M5 couvrant la fenêtre
         MqlRates m5[];
         ArraySetAsSeries(m5, true);
         if(atrD > 0 && CopyRates(sym, PERIOD_M5, 0, nb, m5) >= nb)
           {
            double ref = buy ? m5[0].high : m5[0].low;
            for(int q = 1; q < nb; q++)
               if(m5[q].time >= opened - 300)
                  ref = buy ? MathMax(ref, m5[q].high) : MathMin(ref, m5[q].low);
            double move = buy ? ref - bid : ask - ref;
            string kf = p + "fast" + IntegerToString((long)(TimeCurrent() / 3600));
            if(move >= FastMoveATR * atrD && Once(kf))
              {
               msg += head + StringFormat("MOUVEMENT BRUTAL : le prix a reculé de %s (%.2f ATR) en %d min contre la position. "
                                          "Cherche la cause tout de suite : CLOSE seulement si une vraie actualité casse le scénario, "
                                          "et dans ce cas ajoute dans plan.csv une zone dans l'autre sens, à jouer sur rebond. "
                                          "Sans actu, garde : le SL fait son travail.\n",
                                          DoubleToString(move, dg), move / atrD, FastMoveMinutes);
               urgentFire = true;
              }
           }
        }

      // 4. Élan qui s'inverse en H1 (au plus une fois toutes les 2 heures par position)
      datetime bar1 = iTime(sym, PERIOD_H1, 1);
      if(bar1 > opened)
        {
         bool rev = buy ? (iClose(sym, PERIOD_H1, 1) < iLow(sym, PERIOD_H1, 2))
                        : (iClose(sym, PERIOD_H1, 1) > iHigh(sym, PERIOD_H1, 2));
         string kl = p + "h1last";
         double last = GlobalVariableCheck(kl) ? GlobalVariableGet(kl) : 0;
         if(rev && (double)bar1 - last >= 7200)
           {
            GlobalVariableSet(kl, (double)bar1);
            msg += head + "la dernière bougie H1 a clôturé " + (buy ? "sous le plus bas" : "au-dessus du plus haut") +
                   " de la précédente (élan qui s'inverse).\n";
           }
        }

      // 5. Annonce économique dans les 30 minutes
      for(int j = 0; j < ArraySize(newsTimes); j++)
        {
         long dt = (long)(newsTimes[j] - now);
         if(dt > 0 && dt <= 30 * 60 && Once(p + "news" + IntegerToString((long)newsTimes[j])))
            msg += head + "annonce économique majeure à " + TimeToString(newsTimes[j], TIME_MINUTES) + " (heure de Cayenne).\n";
        }

      // 6. Le soir, position gardée pour la nuit (une fois par jour)
      if(t.hour >= 20 && Once(p + "soir" + today))
         msg += head + "position encore ouverte ce soir, elle va passer la nuit.\n";
     }

   if(msg != "")
      QueueFire(msg);
  }

void QueueFire(const string msg)
  {
   pendingFire += msg;
   if(StringLen(pendingFire) > 3000)
      pendingFire = StringSubstr(pendingFire, StringLen(pendingFire) - 3000);
  }

string JsonEscape(string s)
  {
   StringReplace(s, "\\", "\\\\");
   StringReplace(s, "\"", "\\\"");
   StringReplace(s, "\n", "\\n");
   StringReplace(s, "\r", "");
   StringReplace(s, "\t", " ");
   return s;
  }

//+------------------------------------------------------------------+
//| v1.53 : étiquette du compte en tête de chaque réveil              |
//+------------------------------------------------------------------+
string ActionsFileName()
  {
   string file = ActionsURL;
   int    pos  = -1, k = 0;
   while((k = StringFind(ActionsURL, "/", k)) >= 0)
     {
      pos = k;
      k++;
     }
   if(pos >= 0)
      file = StringSubstr(ActionsURL, pos + 1);
   return file;
  }

string AccountTag()
  {
   bool   real = (AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_REAL);
   string file = ActionsFileName();
   return StringFormat("[%s] compte %I64d · données : xm.csv branche %s · ordres de Claude : %s",
                       real ? "RÉEL" : "DÉMO", AccountInfoInteger(ACCOUNT_LOGIN), DataBranch, file);
  }

void SendPendingFire()
  {
   // v1.44 : le compteur et l'affichage repartent à zéro chaque jour, même sans événement
   string today = TodayCayenne();
   if(fireDay != today)
     {
      fireDay    = today;
      firesToday = 0;
      if(StringFind(routineStatus, "limite") == 0)
         routineStatus = "compteur de réveils remis à zéro";
     }
   if(pendingFire == "" || RoutineURL == "" || RoutineToken == "")
      return;
   if(firesToday >= RoutineMaxPerDay)
     {
      routineStatus = "limite de " + IntegerToString(RoutineMaxPerDay) + " réveils atteinte aujourd'hui";
      pendingFire   = "";
      return;
     }
   if(!urgentFire && lastFire > 0 && TimeLocal() - lastFire < RoutineMinMinutes * 60)
      return;                           // trop tôt : on regroupera avec les prochains événements
   if(urgentFire && lastFire > 0 && TimeLocal() - lastFire < 60)
      return;                           // v1.49 : demande de feu vert : au plus une minute d'attente

   // Données fraîches pour Claude avant de le réveiller
   if(GitHubToken != "")
      PushData();

   string text = AccountTag() + "\n" +
                 "Événements détectés par l'EA à " + TimeToString(CayenneNow(), TIME_DATE | TIME_MINUTES) +
                 " (heure de Cayenne) :\n" + pendingFire;
   string body = "{\"text\":\"" + JsonEscape(text) + "\"}";
   char   data[], result[];
   string rh;
   int n = StringToCharArray(body, data, 0, WHOLE_ARRAY, CP_UTF8);
   if(n > 0)
      ArrayResize(data, n - 1);
   string headers = "Authorization: Bearer " + RoutineToken + "\r\n" +
                    "anthropic-beta: experimental-cc-routine-2026-04-01\r\n" +
                    "anthropic-version: 2023-06-01\r\n" +
                    "Content-Type: application/json\r\n";
   ResetLastError();
   int code = WebRequest("POST", RoutineURL, headers, 20000, data, result, rh);
   lastFire = TimeLocal();
   if(code == -1)
     {
      int err = GetLastError();
      routineStatus = (err == 4014) ? "réveil bloqué : ajoute https://api.anthropic.com dans Outils > Options > Expert Advisors > WebRequest"
                                    : "réveil impossible (erreur WebRequest " + IntegerToString(err) + ")";
      return;                           // on garde les événements pour réessayer
     }
   if(code >= 200 && code < 300)
     {
      firesToday++;
      routineStatus = "dernier réveil le " + TimeToString(CayenneNow(), TIME_DATE | TIME_MINUTES);
      pendingFire   = "";
      urgentFire    = false;
      Print("Réveil de Claude envoyé : ", text);
      return;
     }
   string resp = CharArrayToString(result, 0, WHOLE_ARRAY, CP_UTF8);
   string m    = JsonStr(resp, "message");
   if(code == 401 || code == 403)
      routineStatus = "réveil refusé : jeton ou adresse de la routine incorrects (HTTP " + IntegerToString(code) + ")";
   else
      routineStatus = "réveil refusé (HTTP " + IntegerToString(code) + (m != "" ? " : " + m : "") + ")";
   if(code != 429)
      pendingFire = "";                 // erreur définitive : on n'insiste pas
  }

//+------------------------------------------------------------------+
//| Gestion des positions ouvertes                                   |
//+------------------------------------------------------------------+
void ManagePositions()
  {
   MqlDateTime t;
   TimeToStruct(CayenneNow(), t);
   bool fridayClose = (t.day_of_week == 5 && t.hour >= FridayCloseHour);

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong tk = PositionGetTicket(i);
      if(tk == 0 || PositionGetInteger(POSITION_MAGIC) != Magic)
         continue;
      string sym = PositionGetString(POSITION_SYMBOL);

      if(fridayClose)
        {
         trade.SetTypeFillingBySymbol(sym);
         if(trade.PositionClose(tk))
            Print(sym, " : position fermée avant le week-end");
         continue;
        }

      // Coup du mois : géré à part (pyramide), pas de verrouillage ni de suivi classique
      if(StringFind(PositionGetString(POSITION_COMMENT), "COUP:") == 0)
         continue;

      // Gain verrouillé : dès le seuil du verrou (v1.55 : en fois le risque), le SL garantit le gain prévu
      LockProfit(tk);
      // Sortie quand l'élan s'essouffle : SL derrière les dernières bougies H1
      TrailPosition(tk);
      if(!PositionSelectByTicket(tk))
         continue;

      // Stop au prix d'entrée une fois l'objectif 1 atteint
      string cm = PositionGetString(POSITION_COMMENT);
      if(StringFind(cm, "AI:") != 0)
         continue;
      double tp1  = StringToDouble(StringSubstr(cm, 3));
      double open = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl   = PositionGetDouble(POSITION_SL);
      double tp   = PositionGetDouble(POSITION_TP);
      if(tp1 <= 0)
         continue;
      long type = PositionGetInteger(POSITION_TYPE);
      if(type == POSITION_TYPE_SELL)
        {
         double ask = SymbolInfoDouble(sym, SYMBOL_ASK);
         if(ask <= tp1 && (sl == 0 || sl > open))
            if(trade.PositionModify(tk, open, tp))
               Print(sym, " : objectif 1 atteint, stop remonté au prix d'entrée");
        }
      else
        {
         double bid = SymbolInfoDouble(sym, SYMBOL_BID);
         if(bid >= tp1 && (sl == 0 || sl < open))
            if(trade.PositionModify(tk, open, tp))
               Print(sym, " : objectif 1 atteint, stop remonté au prix d'entrée");
        }
     }
   if(!fridayClose)
      ManageCoup(CoupMonth());
  }

//+------------------------------------------------------------------+
//| Coup du mois (v1.45) : pyramide                                   |
//| Tous les CoupAddStepR × risque de départ en sens favorable, l'EA  |
//| ajoute une position (CoupAddFactor × la mise de départ) et place  |
//| le SL de toutes les positions sur le prix d'entrée moyen : la     |
//| pyramide ne peut plus perdre (hors écart de cotation). Après le   |
//| dernier ajout, le SL commun suit les bougies H1.                  |
//+------------------------------------------------------------------+
void ManageCoup(const string month)
  {
   string g = "PE_CG_" + month + "_";
   if(!GlobalVariableCheck(g + "D"))
      return;
   double D    = GlobalVariableGet(g + "D");
   double e1   = GlobalVariableGet(g + "E1");
   double l1   = GlobalVariableGet(g + "L1");
   int    nAdd = (int)GlobalVariableGet(g + "N");
   int    dir  = (int)GlobalVariableGet(g + "DIR");
   if(D <= 0 || l1 <= 0 || dir == 0)
      return;

   // Positions du coup en cours
   ulong  legs[];
   string sym = "";
   double sumVol = 0, sumPx = 0, curSl = 0, tp = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong tk = PositionGetTicket(i);
      if(tk == 0 || PositionGetInteger(POSITION_MAGIC) != Magic)
         continue;
      if(PositionGetString(POSITION_COMMENT) != "COUP:" + month)
         continue;
      int m = ArraySize(legs);
      ArrayResize(legs, m + 1);
      legs[m] = tk;
      sym     = PositionGetString(POSITION_SYMBOL);
      double v = PositionGetDouble(POSITION_VOLUME);
      sumVol += v;
      sumPx  += v * PositionGetDouble(POSITION_PRICE_OPEN);
      double s = PositionGetDouble(POSITION_SL);
      if(s > 0)
         curSl = (curSl == 0) ? s : (dir == 1 ? MathMax(curSl, s) : MathMin(curSl, s));
      tp = PositionGetDouble(POSITION_TP);
     }
   if(ArraySize(legs) == 0 || sym == "")
      return;

   int    dg      = SymDigits(sym);
   double point   = SymbolInfoDouble(sym, SYMBOL_POINT);
   double bid     = SymbolInfoDouble(sym, SYMBOL_BID);
   double ask     = SymbolInfoDouble(sym, SYMBOL_ASK);
   double spread  = ask - bid;
   double minStop = (double)SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL) * point;
   if(bid <= 0 || ask <= 0)
      return;
   double gainR = (dir == 1) ? (bid - e1) / D : (e1 - ask) / D;
   double newSl = 0;

   // 1. Ajout d'une position au palier suivant
   if(nAdd < CoupMaxAdds && gainR >= (nAdd + 1) * CoupAddStepR)
     {
      double vStep = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
      double vMin  = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
      double add   = MathFloor(l1 * CoupAddFactor / vStep) * vStep;
      double mpl   = 0;
      if(OrderCalcMargin(dir == 1 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, sym, 1.0, dir == 1 ? ask : bid, mpl) && mpl > 0)
         add = MathMin(add, MathFloor(AccountInfoDouble(ACCOUNT_MARGIN_FREE) * 0.9 / mpl / vStep) * vStep);
      nAdd++;
      GlobalVariableSet(g + "N", nAdd);          // palier consommé, même si l'ajout est impossible
      if(add >= vMin)
        {
         trade.SetTypeFillingBySymbol(sym);
         bool ok = (dir == 1) ? trade.Buy(add, sym, 0, curSl, tp, "COUP:" + month)
                              : trade.Sell(add, sym, 0, curSl, tp, "COUP:" + month);
         if(ok && (trade.ResultRetcode() == TRADE_RETCODE_DONE || trade.ResultRetcode() == TRADE_RETCODE_PLACED))
           {
            sumVol += add;
            sumPx  += add * trade.ResultPrice();
            int m = ArraySize(legs);
            ArrayResize(legs, m + 1);
            legs[m] = trade.ResultOrder();
            QueueFire(StringFormat("COUP DU MOIS %s : ajout n°%d de %.2f lot à %s (gain %.1f R), SL commun placé sur le prix moyen.\n",
                                   sym, nAdd, add, DoubleToString(trade.ResultPrice(), dg), gainR));
           }
         else
            Print(sym, " : ajout du coup refusé : ", trade.ResultRetcodeDescription());
        }
      // SL commun sur le prix d'entrée moyen (+ un peu de marge pour l'écart de cotation)
      double avg = sumPx / sumVol;
      newSl = (dir == 1) ? avg + 2 * spread : avg - 2 * spread;
     }
   // 2. Après le dernier ajout : le SL commun suit les 2 dernières bougies H1
   else
      if(nAdd >= CoupMaxAdds)
        {
         int n = MathMax(1, TrailBarsH1);
         if(dir == 1)
           {
            double lo = iLow(sym, PERIOD_H1, 1);
            for(int k = 2; k <= n; k++)
               lo = MathMin(lo, iLow(sym, PERIOD_H1, k));
            if(lo > 0)
               newSl = lo - spread;
           }
         else
           {
            double hi = iHigh(sym, PERIOD_H1, 1);
            for(int k = 2; k <= n; k++)
               hi = MathMax(hi, iHigh(sym, PERIOD_H1, k));
            if(hi > 0)
               newSl = hi + 2 * spread;
           }
        }
   if(newSl <= 0)
      return;
   newSl = NormalizeDouble(newSl, dg);

   // Le SL ne fait que se resserrer et doit rester à distance du prix
   if(dir == 1 && (newSl <= curSl + point || newSl >= bid - minStop))
      return;
   if(dir == -1 && ((curSl > 0 && newSl >= curSl - point) || newSl <= ask + minStop))
      return;
   for(int j = 0; j < ArraySize(legs); j++)
      if(PositionSelectByTicket(legs[j]))
         trade.PositionModify(legs[j], newSl, PositionGetDouble(POSITION_TP));
   Print(sym, " : coup du mois, SL commun à ", DoubleToString(newSl, dg));
   pushNeeded = true;
  }

//+------------------------------------------------------------------+
//| Envoi des données XM vers GitHub (branche DataBranch, xm.csv)     |
//| WebRequest ne fait que GET/POST : on passe par l'API Git          |
//| (blob → arbre → commit → fusion dans la branche).                 |
//+------------------------------------------------------------------+
string D(double v, int dg) { return DoubleToString(v, dg); }

// v1.55 : réglages clés, écrits dans xm.csv pour vérifier qu'ils sont bien chargés
string SettingsStr()
  {
   return (RebondDirect ? "rebonds en entrée directe au bord de la zone (stop du plan) / " : "") +
          ((RebondM1 && !RebondDirect) ? "rebonds M1 (preuve " + IntegerToString(M1StructBars) + " bougies, mèche " + D(M1WickMinRatio, 2) +
                      ", sens M5 " + (M1RequireM5Dir ? "oui" : "non") + ", spread max " + D(M1SpreadMaxPct, 0) + "%) / " : "") +
          "risque " + D(RiskPercent, 1) + "% / positions " + IntegerToString(MaxPositions) +
          " / pertes max par jour " + IntegerToString(MaxLossesPerDay) +
          " / ratio min " + D(MinRR, 2) + " / gain min " + D(MinGainMoney, 0) +
          " / filtre du jour " + (DayFilter ? "oui" : "non") +
          " / stop min " + D(MinStopATR, 2) + " ATR / preuve max " + D(ConfirmMaxATR, 2) + " ATR" +
          " / pause annonces " + IntegerToString(NewsMinutes) + " min" +
          " / entrées " + IntegerToString(EntryStartHour) + "h-" + IntegerToString(EntryEndHour) + "h" +
          " / vendredi " + IntegerToString(FridayCloseHour) + "h" +
          " / verrou " + LockSetting() +
          " / suivi " + (TrailEnabled ? (RebTrailStartR > 0 ? "rebonds " + D(RebTrailStartR, 2) + "R, cassures " : "") + D(TrailStartR, 2) + "R " + IntegerToString(TrailBarsH1) + " H1" : "non") +
          " / cassures " + (BreakoutZones ? "oui" : "non") +
          " / feu vert " + (ConfirmEntries ? "oui" : "non") +
          " / feu vert anticipé " + (ArmEnabled ? IntegerToString(ArmValidMin) + " min" : "non") +
          " / indices US après " + (IndexSymbols != "" ? IndexOpenNY + " New York" + (IndexDelayMin > 0 ? " +" + IntegerToString(IndexDelayMin) + " min" : "") : "sans règle") +
          " / coup " + (CoupEnabled ? D(CoupRiskPercent, 0) + "%" + (CoupBreakout ? " (cassure COUP incluse)" : "") : "non") +
          " / tolérance de zone " + D(ZoneNearATR, 2) + " ATR" +
          " / places prioritaires selon le gain possible " + (PriorityNeedsGain ? "oui" : "non") +
          " / pause " + (Paused ? "oui" : "non") +
          " / compte réel autorisé " + (AllowRealAccount ? "oui" : "non");
  }

string Clean(string s)
  {
   StringReplace(s, ";", ",");
   StringReplace(s, "\n", " ");
   StringReplace(s, "\r", " ");
   return s;
  }

string TimeStr(datetime t)
  {
   string s = TimeToString(t, TIME_DATE | TIME_MINUTES);
   StringReplace(s, ".", "-");
   return s;
  }

string DateStr(datetime t)
  {
   string s = TimeToString(t, TIME_DATE);
   StringReplace(s, ".", "-");
   return s;
  }

void AddBars(string &s, string sym, ENUM_TIMEFRAMES tf, string tfName, int count, int off, int dg)
  {
   MqlRates r[];
   ArraySetAsSeries(r, false);
   int n = CopyRates(sym, tf, 0, count, r);
   for(int i = 0; i < n; i++)
     {
      // D1 : date du serveur XM ; H1/M15 : heure UTC d'ouverture de la bougie
      string t = (tf == PERIOD_D1) ? DateStr(r[i].time) : TimeStr(r[i].time - off);
      s += "BAR;" + sym + ";" + tfName + ";" + t + ";" + D(r[i].open, dg) + ";" + D(r[i].high, dg) + ";" +
           D(r[i].low, dg) + ";" + D(r[i].close, dg) + ";" + IntegerToString(r[i].tick_volume) + "\n";
     }
  }

string BuildDataCsv()
  {
   int off = (int)MathRound((double)(TimeTradeServer() - TimeGMT()) / 3600.0) * 3600; // décalage serveur XM / UTC
   string s = "#ver;1\n";
   s += "#generated_utc;" + TimeStr(TimeGMT()) + "\n";
   s += "#server_utc_offset_h;" + IntegerToString(off / 3600) + "\n";
   s += "#times;BAR D1 = date serveur XM, BAR H1/M15/M5, POS et DEAL = heure UTC\n";
   string mode = AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO ? "DEMO" : "REAL";
   s += "ACCOUNT;" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + ";" + AccountInfoString(ACCOUNT_SERVER) + ";" +
        AccountInfoString(ACCOUNT_CURRENCY) + ";" + D(AccountInfoDouble(ACCOUNT_BALANCE), 2) + ";" +
        D(AccountInfoDouble(ACCOUNT_EQUITY), 2) + ";" + D(AccountInfoDouble(ACCOUNT_MARGIN_FREE), 2) + ";" + mode + "\n";
   string why = BlockReason();
   s += "EA;plan=" + planDate + ";entrees=" + (why == "" ? "autorisees" : Clean(why)) + ";erreur=" + Clean(lastError) +
        ";risque=" + D(RiskPercent, 2) + ";maxpos=" + IntegerToString(MaxPositions) + ";mode=" + EntryModeName() +
        ";suivi=" + (TrailEnabled ? "H1" : "non") + ";ordres_claude=" + (ActionsEnabled ? "oui" : "non") +
        ";dernier_ordre=" + Clean(actionStatus) + ";reveil=" + Clean(routineStatus) +
        ";coup=" + (!CoupEnabled ? "désactivé" : (CoupUsedThisMonth() ? "déjà joué ce mois" : "disponible ce mois")) +
        ";prioritaires=" + IntegerToString(PriorityZones) + ";feu_vert=" + (UseConfirm() ? "oui" : "non") +
        ";cassure=" + (BreakoutZones ? "oui" : "non") + ";verrou=" + LockSetting() +
        (lockStatus != "" ? " - " + Clean(lockStatus) : "") +
        ";version=" + EA_VERSION + ";reglages=" + Clean(SettingsStr()) + "\n";

   s += "#ZONE;symbole;sens;zone_bas;zone_haut;sl_jour;tp;tp1;touchee;etat\n";
   for(int i = 0; i < ArraySize(zones); i++)
     {
      int dg = SymDigits(zones[i].sym);
      s += "ZONE;" + zones[i].sym + ";" + (zones[i].dir == 1 ? "BUY" : "SELL") + ";" + D(zones[i].zlo, dg) + ";" +
           D(zones[i].zhi, dg) + ";" + D(zones[i].slDay, dg) + ";" + D(zones[i].tp, dg) + ";" + D(zones[i].tp1, dg) + ";" +
           (zones[i].touched ? "1" : "0") + ";" +
           (zones[i].reserve ? (CanReachGain(zones[i]) ? "réserve : "
                                : StringFormat("réserve (gain max %.0f %s < %.0f) : ", zones[i].gainMax, AccountInfoString(ACCOUNT_CURRENCY), MinGainMoney)) : "") +
           Clean(zones[i].status + ArmTag(zones[i])) + "\n";
     }

   s += "#POS;ticket;symbole;type;volume;ouverture_utc;prix_ouverture;sl;tp;prix_actuel;profit;swap;magic;commentaire\n";
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong tk = PositionGetTicket(i);
      if(tk == 0)
         continue;
      string sym = PositionGetString(POSITION_SYMBOL);
      int dg = SymDigits(sym);
      s += "POS;" + IntegerToString((long)tk) + ";" + sym + ";" +
           (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? "BUY" : "SELL") + ";" +
           LotStr(sym, PositionGetDouble(POSITION_VOLUME)) + ";" + TimeStr((datetime)PositionGetInteger(POSITION_TIME) - off) + ";" +
           D(PositionGetDouble(POSITION_PRICE_OPEN), dg) + ";" + D(PositionGetDouble(POSITION_SL), dg) + ";" +
           D(PositionGetDouble(POSITION_TP), dg) + ";" + D(PositionGetDouble(POSITION_PRICE_CURRENT), dg) + ";" +
           D(PositionGetDouble(POSITION_PROFIT), 2) + ";" + D(PositionGetDouble(POSITION_SWAP), 2) + ";" +
           IntegerToString(PositionGetInteger(POSITION_MAGIC)) + ";" + Clean(PositionGetString(POSITION_COMMENT)) + "\n";
     }

   s += "#DEAL;ticket;heure_utc;symbole;type;entree;volume;prix;profit;swap;commission;magic;position;commentaire\n";
   if(HistorySelect(TimeCurrent() - 7 * 86400, TimeCurrent() + 60))
     {
      for(int i = 0; i < HistoryDealsTotal(); i++)
        {
         ulong tk = HistoryDealGetTicket(i);
         if(tk == 0)
            continue;
         string sym = HistoryDealGetString(tk, DEAL_SYMBOL);
         int dg = (sym == "") ? 2 : SymDigits(sym);
         string typ = EnumToString((ENUM_DEAL_TYPE)HistoryDealGetInteger(tk, DEAL_TYPE));
         string ent = EnumToString((ENUM_DEAL_ENTRY)HistoryDealGetInteger(tk, DEAL_ENTRY));
         StringReplace(typ, "DEAL_TYPE_", "");
         StringReplace(ent, "DEAL_ENTRY_", "");
         s += "DEAL;" + IntegerToString((long)tk) + ";" + TimeStr((datetime)HistoryDealGetInteger(tk, DEAL_TIME) - off) + ";" +
              sym + ";" + typ + ";" + ent + ";" + LotStr(sym, HistoryDealGetDouble(tk, DEAL_VOLUME)) + ";" +
              D(HistoryDealGetDouble(tk, DEAL_PRICE), dg) + ";" + D(HistoryDealGetDouble(tk, DEAL_PROFIT), 2) + ";" +
              D(HistoryDealGetDouble(tk, DEAL_SWAP), 2) + ";" + D(HistoryDealGetDouble(tk, DEAL_COMMISSION), 2) + ";" +
              IntegerToString(HistoryDealGetInteger(tk, DEAL_MAGIC)) + ";" +
              IntegerToString(HistoryDealGetInteger(tk, DEAL_POSITION_ID)) + ";" + Clean(HistoryDealGetString(tk, DEAL_COMMENT)) + "\n";
        }
     }

   string syms[];
   int ns = StringSplit(DataSymbols, ',', syms);
   s += "#QUOTE;symbole;bid;ask;spread_points;digits;stops_level_points\n";
   for(int i = 0; i < ns; i++)
     {
      string sym = syms[i];
      StringTrimLeft(sym);
      StringTrimRight(sym);
      if(sym == "" || !SymbolSelect(sym, true))
         continue;
      int dg = SymDigits(sym);
      s += "QUOTE;" + sym + ";" + D(SymbolInfoDouble(sym, SYMBOL_BID), dg) + ";" + D(SymbolInfoDouble(sym, SYMBOL_ASK), dg) + ";" +
           IntegerToString(SymbolInfoInteger(sym, SYMBOL_SPREAD)) + ";" + IntegerToString(dg) + ";" +
           IntegerToString(SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL)) + "\n";
     }
   s += "#BAR;symbole;unite;heure;open;high;low;close;volume_ticks\n";
   for(int i = 0; i < ns; i++)
     {
      string sym = syms[i];
      StringTrimLeft(sym);
      StringTrimRight(sym);
      if(sym == "" || !SymbolSelect(sym, true))
         continue;
      int dg = SymDigits(sym);
      AddBars(s, sym, PERIOD_D1, "D1", 120, off, dg);
      AddBars(s, sym, PERIOD_H1, "H1", 120, off, dg);
      AddBars(s, sym, PERIOD_M15, "M15", 96, off, dg);
      AddBars(s, sym, PERIOD_M5, "M5", 144, off, dg);   // 12 dernières heures, pour vérifier les entrées M5
     }
   return s;
  }

string Base64(const string text)
  {
   uchar src[], dst[], key[];
   int n = StringToCharArray(text, src, 0, WHOLE_ARRAY, CP_UTF8);
   if(n > 0)
      ArrayResize(src, n - 1);          // retire le zéro final
   if(CryptEncode(CRYPT_BASE64, src, key, dst) <= 0)
      return "";
   return CharArrayToString(dst);
  }

// Première valeur texte d'une clé dans une réponse JSON de GitHub
string JsonStr(const string s, const string key)
  {
   int p = StringFind(s, "\"" + key + "\"");
   if(p < 0)
      return "";
   p = StringFind(s, ":", p);
   if(p < 0)
      return "";
   int a = StringFind(s, "\"", p + 1);
   if(a < 0)
      return "";
   int b = StringFind(s, "\"", a + 1);
   if(b < 0)
      return "";
   return StringSubstr(s, a + 1, b - a - 1);
  }

int Gh(const string method, const string path, const string body, string &resp)
  {
   char data[], result[];
   string rh;
   string headers = "Authorization: Bearer " + GitHubToken + "\r\n" +
                    "Accept: application/vnd.github+json\r\n" +
                    "X-GitHub-Api-Version: 2022-11-28\r\n" +
                    "User-Agent: PlanExecutor-MT5\r\n" +
                    "Content-Type: application/json\r\n";
   if(body != "")
     {
      int n = StringToCharArray(body, data, 0, WHOLE_ARRAY, CP_UTF8);
      if(n > 0)
         ArrayResize(data, n - 1);
     }
   ResetLastError();
   int code = WebRequest(method, "https://api.github.com/repos/" + GitHubRepo + path, headers, 30000, data, result, rh);
   resp = CharArrayToString(result, 0, WHOLE_ARRAY, CP_UTF8);
   if(code == -1)
     {
      int err = GetLastError();
      if(err == 4014)
         pushStatus = "envoi bloqué : ajoute https://api.github.com dans Outils > Options > Expert Advisors > WebRequest";
      else
         pushStatus = "envoi impossible (erreur WebRequest " + IntegerToString(err) + ")";
     }
   return code;
  }

string GhError(const string step, int code, const string resp)
  {
   if(code == -1)
      return pushStatus;                // déjà rempli par Gh()
   if(code == 401)
      return "jeton GitHub refusé (mal copié ou expiré)";
   if(code == 403 || code == 404)
      return "le jeton n'a pas le droit d'écrire dans " + GitHubRepo + " (Contents : Read and write) — étape " + step;
   string m = JsonStr(resp, "message");
   return "GitHub a refusé l'étape " + step + " (HTTP " + IntegerToString(code) + (m != "" ? " : " + m : "") + ")";
  }

void PushData()
  {
   lastPush   = TimeLocal();
   pushNeeded = false;

   string b64 = Base64(BuildDataCsv());
   if(b64 == "")
     {
      pushStatus = "échec de l'encodage des données";
      return;
     }
   string resp, msg = "Donnees XM " + TimeStr(TimeGMT()) + " UTC";

   // 1. Où en est la branche ?
   int code = Gh("GET", "/git/ref/heads/" + DataBranch, "", resp);
   string parent = "";
   if(code == 200)
      parent = JsonStr(resp, "sha");
   else
      if(code != 404)
        {
         pushStatus = GhError("lecture de la branche", code, resp);
         return;
        }

   // 2. Le fichier
   code = Gh("POST", "/git/blobs", "{\"content\":\"" + b64 + "\",\"encoding\":\"base64\"}", resp);
   if(code != 201)
     {
      pushStatus = GhError("fichier", code, resp);
      return;
     }
   string blob = JsonStr(resp, "sha");

   // 3. L'arborescence (un seul fichier : xm.csv)
   code = Gh("POST", "/git/trees", "{\"tree\":[{\"path\":\"xm.csv\",\"mode\":\"100644\",\"type\":\"blob\",\"sha\":\"" + blob + "\"}]}", resp);
   if(code != 201)
     {
      pushStatus = GhError("arborescence", code, resp);
      return;
     }
   string tree = JsonStr(resp, "sha");

   // 4. Le commit
   string parents = (parent != "") ? "[\"" + parent + "\"]" : "[]";
   code = Gh("POST", "/git/commits", "{\"message\":\"" + msg + "\",\"tree\":\"" + tree + "\",\"parents\":" + parents + "}", resp);
   if(code != 201)
     {
      pushStatus = GhError("commit", code, resp);
      return;
     }
   string commit = JsonStr(resp, "sha");

   // 5. Mise à jour de la branche (création la première fois, fusion ensuite)
   if(parent == "")
      code = Gh("POST", "/git/refs", "{\"ref\":\"refs/heads/" + DataBranch + "\",\"sha\":\"" + commit + "\"}", resp);
   else
      code = Gh("POST", "/merges", "{\"base\":\"" + DataBranch + "\",\"head\":\"" + commit + "\",\"commit_message\":\"" + msg + "\"}", resp);
   if(code != 201 && code != 204)
     {
      pushStatus = GhError("branche", code, resp);
      return;
     }
   pushStatus = "données XM envoyées à " + TimeToString(CayenneNow(), TIME_MINUTES) + " (heure de Cayenne)";
  }

//+------------------------------------------------------------------+
//| Affichage sur le graphique                                       |
//+------------------------------------------------------------------+
void UpdateComment()
  {
   string s = "Plan de trading du jour — EA exécutant\n";
   if(lastError != "")
      s += "⚠ " + lastError + "\n";
   if(pushStatus != "")
      s += "Données : " + pushStatus + "\n";
   s += "Suivi : " + (TrailEnabled ? "SL qui suit les bougies H1 activé" : "SL fixe") +
        (ActionsEnabled ? " · ordres de Claude activés" : " · ordres de Claude désactivés") + "\n";
   if(actionStatus != "")
      s += "Dernier ordre de Claude : " + actionStatus + "\n";
   if(!RoutineEnabled || RoutineURL == "" || RoutineToken == "")
      s += "Réveil de Claude : désactivé (adresse ou jeton de la routine manquant)\n";
   else
      s += "Réveil de Claude : " + (routineStatus != "" ? routineStatus : "activé, en attente d'un événement") + "\n";
   if(planDate == "")
      s += "Aucun plan chargé\n";
   else
      s += "Plan du " + planDate + (PlanIsToday() ? "" : "  (PÉRIMÉ : aucune entrée)") + "\n";
   s += "Coup du mois : " + (!CoupEnabled ? "désactivé" : (CoupUsedThisMonth() ? "déjà joué ce mois" :
        StringFormat("disponible (risque %.0f %%, %d ajouts)", CoupRiskPercent, CoupMaxAdds))) + "\n";
   string why = BlockReason();
   s += "Entrées : " + (why == "" ? "autorisées" : "bloquées (" + why + ")") + "\n";
   s += StringFormat("Mode : %s · risque %.1f %% · positions %d/%d · pertes du jour %d/%d%s\n",
                     EntryModeName(), RiskPercent, CountPositions(""), MaxPositions, LossesToday(), MaxLossesPerDay,
                     PriorityZones > 0 ? StringFormat(" · %d marchés prioritaires, les autres en réserve", PriorityZones) : "");
   for(int i = 0; i < ArraySize(zones); i++)
     {
      Zone z = zones[i];
      int dg = SymDigits(z.sym);
      s += StringFormat("%s%s %s zone %s–%s : %s\n", (PriorityZones > 0 && !z.done) ? (z.reserve ? "[réserve] " : "[prioritaire] ") : "",
                        z.sym, z.dir == 1 ? "ACHAT" : "VENTE",
                        DoubleToString(z.zlo, dg), DoubleToString(z.zhi, dg), z.status);
     }
   Comment(s);
  }
//+------------------------------------------------------------------+
