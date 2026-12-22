
functions {
  real partial_sum_lpmf(array[] int slice_obs,
                        int start, int end,
                        vector AGB, vector TopHt, vector RD,
                        array[] int plot_id, array[] int fortype_id, array[] int eco_id,
                        real a0, real a1, real k, real sigma,
                        vector b_fortype, vector b_eco, vector b_plot) {
    real lp = 0;
    for (n in start:end) {
      real Asym = a0 + b_fortype[fortype_id[n]] + b_eco[eco_id[n]]
                  + b_plot[plot_id[n]] + a1 * RD[n];
      real mu = Asym * (1 - exp(-k * TopHt[n]));
      lp += normal_lpdf(AGB[n] | mu, sigma);
    }
    return lp;
  }
}
data {
  int<lower=0> N;
  int<lower=0> J;           // number of plots
  int<lower=0> K;           // number of forest types
  int<lower=0> E;           // number of ecoregions
  array[N] int<lower=1,upper=J> plot_id;
  array[N] int<lower=1,upper=K> fortype_id;
  array[N] int<lower=1,upper=E> eco_id;
  vector[N] AGB;            // AGB/100 (scaled Mg/ha)
  vector[N] TopHt;          // height in METERS (not scaled)
  vector[N] RD;
  int<lower=1> grainsize;
}
parameters {
  real<lower=0.5, upper=10.0> a0;         // 50-1000 Mg/ha
  real<lower=0, upper=5.0> a1;            // 0-500 Mg/ha per unit RD (positive)
  real<lower=0.005, upper=0.50> k;        // meter-scale rate; prevents near-linear
  real<lower=0> sigma;
  real<lower=0, upper=3.0> sigma_fortype; // max 300 Mg/ha among forest types
  real<lower=0, upper=3.0> sigma_eco;     // max 300 Mg/ha among ecoregions
  real<lower=0, upper=3.0> sigma_plot;    // max 300 Mg/ha among plots
  vector[K] z_fortype;
  vector[E] z_eco;
  vector[J] z_plot;
}
transformed parameters {
  vector[K] b_fortype = sigma_fortype * z_fortype;
  vector[E] b_eco = sigma_eco * z_eco;
  vector[J] b_plot = sigma_plot * z_plot;
}
model {
  // Priors (AGB/100, TopHt in meters)
  a0 ~ normal(3.0, 1.5);           // ~300 Mg/ha, most mass 50-600
  a1 ~ normal(1.5, 1.0);           // ~150 Mg/ha per unit RD
  k  ~ normal(0.06, 0.04);         // meter-scale; 80% at 30m ~ 0.054
  sigma ~ exponential(3.0);         // mean 0.33 -> 33 Mg/ha residual
  sigma_fortype ~ exponential(3.0);
  sigma_eco ~ exponential(3.0);
  sigma_plot ~ exponential(3.0);

  z_fortype ~ std_normal();
  z_eco ~ std_normal();
  z_plot ~ std_normal();

  // Likelihood via reduce_sum (auto partitions across threads)
  array[N] int seq_obs;
  for (n in 1:N) seq_obs[n] = n;

  target += reduce_sum(partial_sum_lpmf, seq_obs, grainsize,
                       AGB, TopHt, RD, plot_id, fortype_id, eco_id,
                       a0, a1, k, sigma, b_fortype, b_eco, b_plot);
}
generated quantities {
  // Plot asymptote at full stocking (RD = 0.6) for every plot
  vector[J] Asym_plot;
  for (j in 1:J) {
    Asym_plot[j] = a0 + b_plot[j];
  }

  // Forest type effects (mean across eco and plot)
  vector[K] Asym_fortype;
  for (kk in 1:K) {
    Asym_fortype[kk] = a0 + b_fortype[kk] + a1 * 0.6;
  }

  // Ecoregion effects
  vector[E] Asym_eco;
  for (e in 1:E) {
    Asym_eco[e] = a0 + b_eco[e] + a1 * 0.6;
  }
}

