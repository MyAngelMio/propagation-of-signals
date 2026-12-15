%% Initializations

clear
close all
format long g
clc

%% Data loading 

% PROVIDED DATA FILES
%
% The provided data files have the name given as
%
% Omnidir_{SCN}_freq2500_height{HEIGHT}_pindv0.mat
%
% where:
%
%      - SCN:    'ScnI' or 'ScnII', referring to the measurement scenarios
%                described in the slides "Measurement Environments:
%                Environment I" and "Measurement Environments: Environment
%                II", respectively, of the section "What we have" from the
%                slides of the Communications Project.
%      - HEIGHT: '15m', '25m', '35m', '45m', '60m', '75m', '90m' or '105m',
%                referring to the UAV flight altitude with respect to the
%                ground. The flight altitude is constant. The height of the
%                BS is around 15m.

% -------------------------------------------------------------------------
% Here just select the path to the file you want to use
load('Omnidir_ScnII_freq2500_height15m_pindv0') % Example for Scn. II (15m)
% -------------------------------------------------------------------------

%% Access to the data

% The channel for the i-th snapshot (or position) of the UAV can be
% represented as (see the slide "Signal Analysis: MPCs and Snapshots" of
% the section "What we have" from the slides of the Communications Project
% for more details):
%
%               M
% h_i(t,tau) = sum alpha_{i,l} * exp(j*2*pi*t*nu_{i,l}) * delta(tau-tau_{i,l})
%              l=1
%
% The values of M, alpha, nu, tau and t are obtained from the provided data
% files as indicated below. Furthermore, because we know the position of
% the UAV for each time instant, a vector d is also provided, which
% contains the horizontal distance (projection in 2-D of the true distance)
% between the TX and the RX for each t value. You can consider d simply as
% the distance between the TX and the RX for each t value.
%
% Note: I recommend using the value of horizontal distance (d) instead of
% the time instant (t) for the calculations and the representations. The
% results will be much more easy to understand in that way.
%
% IMPORTANT: Note that, for each snapshot i (or UAV position i) there are a
% total of M values of alpha, nu and tau, corresponding to a different MPC
% each of them. This way, I provide a total of M*I values for alpha, tau,
% and nu, where I is the total number of snapshots (or UAV positions for
% which the channel was evaluated experimentally). The same applies to t
% and d. If we denote by ALPHA the vector containing all the M*I values of
% alpha and D the vector containing all the M*I values of horizontal
% distance, the element ALPHA(1) will correspond to a channel complex
% amplitude coefficient for a MPC corresponding to the horizontal distance
% D(1). The element TAU(1) will be the delay associated to that MPC, where
% TAU denotes the vector containing all the tau values. The same applies
% for the values of t or Doppler frequency. This way, all the M alpha, nu 
% and tau values corresponding to a common snapshot (or UAV position) will 
% have the same the same value of horizontal distance (and time instant,
% t). Note that the values of alpha, tau, nu, t and d are not ordered by
% distance or power. The ordering of the provided vectors may be random,
% however, the value of D(1) corresponds to the same MPC as the values of 
% ALPHA(1), TAU(1) and so on. This way, you can order all the vectors (if
% required) based on the criteria that you consider more adequate.

% EXAMPLES OF ACCESSING THE PROVIDED DATA:

% -------------------------------------------------------------------------
% Number of MPCs per UAV position
M = clusteringAnalysisResults.N;
% -------------------------------------------------------------------------

% -------------------------------------------------------------------------
% Horizontal distance (without taking the difference of height between TX
% and RX into account) for the channel MPCs (in meters)
d = clusteringAnalysisResults.dvecm;
% -------------------------------------------------------------------------

% -------------------------------------------------------------------------
% Time vector for the channel MPCs (in seconds)
t = clusteringAnalysisResults.tsm;
% -------------------------------------------------------------------------

% -------------------------------------------------------------------------
% Complex amplitude values for the channel MPCs (natural units)
alpha = clusteringAnalysisResults.asm;
% -------------------------------------------------------------------------

% -------------------------------------------------------------------------
% Delay values for the channel MPCs (in microseconds, us)
tau = clusteringAnalysisResults.tausm;
% -------------------------------------------------------------------------

% -------------------------------------------------------------------------
% Doppler frequency values for the channel MPCs (in Hz)
nu = clusteringAnalysisResults.vsm;
% -------------------------------------------------------------------------
