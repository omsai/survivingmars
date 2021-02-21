% Model the resource constraints for the Founding Fathers challenge in
% the Surviving Mars video game.
%
% The best recorded time of beating this challenge is 6 days, so we
% want to at least manage that time or do better.  In the interest of
% finding the time bottlenecks, we are not interested in colony
% longterm viability, maintenance, or planetary resource production;
% most buildings don't need to be maintained for 6-7 sols.  This model
% must additionally tackle the scheduling problem of ordering
% transport using rockets and supply pods to minimize the construction
% time, and compare those prefab transport times to local resource
% gathering and building construction.  Therefore the job of this
% model is simply to decide what buildings and resources need to be
% transported to maximize dome comfort and minimize time and cost.  A
% likely strong constraint will be the weight constraint of
% transporting concrete and metals may require planetary mining of
% either all or a partial amount.
%
% Our first objective is to determine the feasibility of importing as many
% pre-fabricated buildings and resources from Earth as possible within
% the cargo constraints of the 3 rockets and disposable cargo supply
% pods, and the starting budget of $8 billion; the 4th rocket needs to
% be set aside for transporting the 12 passengers instead of cargo.
%
% To create the first minimum viable product we will further ignore
% the packing problem of fitting the cargo into 3 rockets and, as soon
% as we have a working model, we will add the packing problem
% constraint.
%
% We may need to consider spending any leftover money on additional
% drones, maybe capped at 20, because dome related construction often
% takes a long time.
%
% It might also be worth spending money on outsourcing research for
% farms to improve dome comfort and create jobs.  Maybe also rush to
% get hanging gardens?
%
% Costs and weights of shipping items from Earth:
%
% | shipped item          |  $m | tons |
% |-----------------------+-----+------|
% | concrete              |  30 |    5 |
% | metals                |  50 |    5 |
% | food                  |  20 |    2 |
% | polymers              |  70 |    2 |
% | machine parts         |  90 |    2 |
% | electronics           | 100 |    2 |
% | drone hub             | 150 |    5 |
% | moisture vaporator    | 200 |    5 |
% | fuel refinery         | 200 |    5 |
% | stirling generator    | 400 |    2 |
% | machine parts factory | 400 |   10 |
% | polymer factory       | 300 |   10 |
% | electronics factory   | 600 |   10 |
% | rc commander          | 300 |   10 |
% | rc explorer           | 400 |   10 |
% | rc transport          | 200 |   10 |
% | drone                 |  30 |    1 |
% | orbital probe         | 100 |    1 |
%
% Planetary building one-time costs and unavoidable daily upkeep:
%
% | building   | cncrt | mtls | plymrs | pwr |  o2 | h2o | tiles     |
% |------------+-------+------+--------+-----+-----+-----+-----------|
% | micro dome |    40 |   30 |        |   5 | 0.5 | 0.5 | 3x10, 1x3 |
% | basic dome |    80 |   20 |     10 |  15 | 1.0 | 1.0 | 6x10      |
%
% | building | cncrt | mtls | plymrs | pwr |
% |----------+-------+------+--------+-----|
% | moxie    |       |    5 |        |   2 |
%
% In-dome building one-time costs:
%
% | building        | cmfrt | cncrt | mtls | pwr | staff | h2o | tiles |
% |-----------------+-------+-------+------+-----+-------+-----+-------|
% | living quarters |       |     6 |      |   1 |    14 |     |    10 |
% | infirmary       |    40 |    10 |      |   2 |     4 |     |     3 |
% | grocer (fs)     |    50 |     5 |      |     |     2 |     |     3 |
% | diner (dfo)     |    60 |     6 |    5 |   2 |     4 |     |     3 |
% | spacebar (dro)  |    60 |    10 |    5 |   2 |     2 |     |    10 |
% | hanging g (dro) |   100 |    ?? |   ?? |  ?? |    ?? |   2 |     0 |
%
% Satisfy interests:
%
% | type      | ideal workplace      | interest | no interest |
% |-----------+----------------------+----------+-------------|
% | none      | non-specialized work | -        | -           |
% | botanist  | farms                | luxury   | social      |
% | engineer  | factories            | dining   | social      |
% | geologist | extractors           | drinking | relaxation  |
% | medic     | infirmary            | luxury   | relaxation  |
% | scientist | research lab         | gaming   | shopping    |
%
% To minimize time, one needs to know typical mining and construction
% times which are not available on the wikis, and hopefully are
% available in the mod documentation bundled with the game
% installation and here:
% https://github.com/HaemimontGames/SurvivingMars
%
% In-game simulation tips:
%
% Choose an 6:6 or 5:7 male-female colonists otherwise much of this
% effort would be wasted!  Also try to get comfort and birth related
% perks: sexy, religious, hippie, party animal, fit; see
% https://survivingmars.fandom.com/wiki/Colonists ... Also save each
% game attempt: for example it would be interesting to document the
% colonist random generation "rolls".
%
% Aim to land rockets all at once and next to eachother.  The rocket
% with the drones should be the last to land so that dust from
% subsequent rockets does not create any forced maintenance.

%%%%%%%%
% Data %
%%%%%%%%

% Initial values.
float: funding = 8000;
float: capacity_rocket = 70;
float: n_rockets = 3;
float: capacity_pod = 10;
float: cost_pod = 100;

% Our goal is to setup buildings, not to ship resources.
enum RESOURCES = {concrete, metals, polymers, machine_parts};
array[RESOURCES] of string: resource_names =
["concrete", "metals", "polymers", "machine_parts"];
array[RESOURCES] of float: resource_shipping_costs = [30, 50, 70, 90];
array[RESOURCES] of float: resource_shipping_weights = [5, 5, 2, 2];

% Vehicles and buildings we're targeting to setup on Mars.
enum ITEMS =
{drone, moisture_vaporator, stirling_generator, micro_dome, moxie,
 living_quarters, infirmary, diner, spacebar};
array[ITEMS] of string: item_names =
["drone", "moisture_vaporator", "stirling_generator", "micro_dome", "moxie",
 "living quarters", "infirmary", "diner", "spacebar"];
% FIXME: Currently, the remaining data below haven't been structured
% in an elegant way to choose between goods imported from Earth or
% locally manufactured on Mars, and so they both are merged together
% in the list below with the first 3 items forceably being shipped
% from Earth and the remaining items being constructed on Mars.  The
% limitation seems to be that MiniZinc allows few if any operations on
% enumerations which would allow subsetting or combining enumerations
% to index the arrays as we would like.  The data must be restructured
% appropriately to allow import or manufacture of goods before moving
% on to tackling the shipment packing problem.  Supply pods are
% expensive and resources like concrete and metal may need to be
% gathered locally.  Local resources must account for gather time.
array[ITEMS] of float: item_shipping_costs = [30, 200, 400, 0, 0, 0, 0, 0, 0];
array[ITEMS] of float: item_shipping_weights = [1, 5, 2, 0, 0, 0, 0, 0, 0];
array[ITEMS, RESOURCES] of float: construction =
[|  0,  0, 0, 0
 |  0,  0, 0, 0
 |  0,  0, 0, 0
 | 40, 30, 0, 0
 |  0,  5, 0, 0
 |  6,  0, 0, 0
 | 10,  0, 0, 0
 |  6,  5, 0, 0
 | 10,  5, 0, 0
 |];
array[ITEMS] of float: power = [0, 0, 20, -5, -2, -1, -2, -2, -2];

%%%%%%%%%%%%%
% Variables %
%%%%%%%%%%%%%
% FIXME: Constrain maximum cost to funding once local production has
% been modelled.
var 0.0..infinity: cost;
var 0.0..infinity: weight;
var 0.0..max(power): power_surplus;
var 0..infinity: n_pods;
var 0..infinity: weight_capacity;
array[RESOURCES] of var 0.0..infinity: n_resources;
array[ITEMS] of var 0..infinity: n_items;

%%%%%%%%%%%%%%%
% Constraints %
%%%%%%%%%%%%%%%

% Fixed variables.
%
% Out-dome buildings
constraint n_items[micro_dome] = 1;
constraint n_items[drone] = 6;
constraint n_items[moisture_vaporator] = 1;
constraint n_items[moxie] = 1;
% In-dome buildings
constraint n_items[living_quarters] = 1;
constraint n_items[infirmary] = 1;
constraint n_items[diner] = 1;
constraint n_items[spacebar] = 1;

% Shipping weight for cargo.
constraint weight =
sum([n_items[i] * item_shipping_weights[i] | i in ITEMS] ++
    [n_resources[r] * resource_shipping_weights[r] | r in RESOURCES]);

% Shipping weight additional capacity using supply pods.
constraint weight_capacity =
n_rockets * capacity_rocket +
n_pods * capacity_pod;
constraint weight_capacity >= weight;

% Shipping import and local construction costs.
constraint cost =
sum([n_items[i] * item_shipping_costs[i] | i in ITEMS] ++
    [n_resources[r] * resource_shipping_costs[r] | r in RESOURCES] ++
    [n_pods * cost_pod] ++
    [n_items[i] * construction[i, r] | i in ITEMS, r in RESOURCES]);

% Power consumption.
constraint power_surplus = sum([n_items[i] * power[i] | i in ITEMS]);

% Construction constraints.
constraint forall(r in RESOURCES)(n_resources[r] =
				  sum([n_items[i] * construction[i, r]
				       | i in ITEMS]));

%%%%%%%%%%%%%%%%%%%%%%
% Objective function %
%%%%%%%%%%%%%%%%%%%%%%

solve minimize cost;

%%%%%%%%%%
% Output %
%%%%%%%%%%

output
["Total cost:     ",
 show_float(4, 0, cost), " / ",
 show_float(4, 0, funding), "\n"] ++
["Power surplus: ",
 show_float(4, 0, sum([n_items[i] * power[i] | i in ITEMS])), "\n"] ++
["Shipped weight: ",
 show_float(4, 0, weight), " / ",
 show_float(3, 0, weight_capacity), "\n"] ++
["Shipped weight capacity broken down by vehicle:\n"] ++
[show_float(2, 0, n_rockets), " x ",
 show_float(2, 0, capacity_rocket), " tons for rockets\n"] ++
[show_float(2, 0, n_pods), " x ",
 show_float(2, 0, capacity_pod), " tons for supply pods\n"] ++
["Shipped weights broken down by resource:\n"] ++
[join(" ", [show_float(3, 0, n_resources[i]), "x",
	    show_float(2, 0, resource_shipping_weights[i]), "tons for",
	    resource_names[i]]) ++ "\n"
 | i in RESOURCES] ++
["Shipped weights broken down by item:\n"] ++
[join(" ", [show_float(3, 0, n_items[i]), "x",
	    show_float(2, 0, item_shipping_weights[i]), "tons for",
	    item_names[i]]) ++ "\n"
 | i in ITEMS[1..3]] ++
["Locally constructed items:\n"] ++
[join(" ", [show_float(3, 0, n_items[i]),
	    item_names[i]]) ++ "\n"
 | i in ITEMS[4..card(ITEMS)]]
;
