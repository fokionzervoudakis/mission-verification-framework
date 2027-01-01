:- include(existential_quantification_rules).

% Each complete element has everything it needs; each other one misses what its name says.
has_action(complete_asset, complete_hover).
has_action(asset_without_endurance, complete_hover).

has_asset(complete_mission, complete_asset).

has_duration_in_seconds(complete_hover, 10).
has_duration_in_seconds(hover_without_waypoint, 10).
has_duration_in_seconds(complete_photo, 10).
has_duration_in_seconds(complete_traverse, 10).
has_duration_in_seconds(traverse_without_start_point, 10).
has_duration_in_seconds(traverse_without_endpoint, 10).

has_endpoint(complete_traverse, waypoint_2).
has_endpoint(traverse_without_duration, waypoint_2).
has_endpoint(traverse_without_start_point, waypoint_2).

has_endurance_in_seconds(complete_asset, 120).
has_endurance_in_seconds(asset_without_action, 120).

has_interval_in_seconds(complete_lidar, 1).
has_interval_in_seconds(lidar_without_hover, 1).

has_start_point(complete_traverse, waypoint_1).
has_start_point(traverse_without_duration, waypoint_1).
has_start_point(traverse_without_endpoint, waypoint_1).

has_waypoint(complete_hover, waypoint_1).
has_waypoint(hover_without_duration, waypoint_1).

is_concurrent_with(complete_lidar, complete_hover).
is_concurrent_with(lidar_without_interval, complete_hover).

% nondet: Prolog may look for a second reason to reject the element.
:- begin_tests(validation).

test(accepts_complete_asset) :- not(invalid_asset(complete_asset)).
test(rejects_asset_without_action, [nondet]) :- invalid_asset(asset_without_action).
test(rejects_asset_without_endurance) :- invalid_asset(asset_without_endurance).

test(accepts_complete_hover) :- not(invalid_hover_action(complete_hover)).
test(rejects_hover_without_duration, [nondet]) :- invalid_hover_action(hover_without_duration).
test(rejects_hover_without_waypoint) :- invalid_hover_action(hover_without_waypoint).

test(accepts_complete_traverse) :- not(invalid_traverse_path_segmentAction(complete_traverse)).
test(rejects_traverse_without_duration, [nondet]) :- invalid_traverse_path_segmentAction(traverse_without_duration).
test(rejects_traverse_without_start_point) :- invalid_traverse_path_segmentAction(traverse_without_start_point).
test(rejects_traverse_without_endpoint, [nondet]) :- invalid_traverse_path_segmentAction(traverse_without_endpoint).

test(accepts_complete_photo) :- not(invalid_photo_surveillance_action(complete_photo)).
test(rejects_photo_without_duration) :- invalid_photo_surveillance_action(photo_without_duration).

test(accepts_complete_lidar) :- not(invalid_lidar_action(complete_lidar)).
test(rejects_lidar_without_interval, [nondet]) :- invalid_lidar_action(lidar_without_interval).
test(rejects_lidar_without_hover) :- invalid_lidar_action(lidar_without_hover).

test(accepts_complete_mission) :- not(invalid_mission(complete_mission)).
test(rejects_mission_without_asset) :- invalid_mission(mission_without_asset).

:- end_tests(validation).
