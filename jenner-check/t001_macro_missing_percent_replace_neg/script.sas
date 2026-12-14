/* mock sample with the same shape as owid-covid-data.csv (8 locations x 12 days) */
libname projet ".";

data projet.covid;
	length iso_code $ 25 continent $ 25 location $ 25;
	do k=1 to 8;
		select (k);
			when (1) do; iso_code="FRA"; continent="Europe"; location="France"; end;
			when (2) do; iso_code="DEU"; continent="Europe"; location="Germany"; end;
			when (3) do; iso_code="BRA"; continent="South America"; location="Brazil"; end;
			when (4) do; iso_code="IND"; continent="Asia"; location="India"; end;
			when (5) do; iso_code="NGA"; continent="Africa"; location="Nigeria"; end;
			when (6) do; iso_code="AUS"; continent="Oceania"; location="Australia"; end;
			when (7) do; iso_code="USA"; continent="North America"; location="United States"; end;
			otherwise do; iso_code="OWID_WRL"; continent=" "; location="World"; end;
		end;
		do d=0 to 11;
			date=mdy(11,1,2020)-14*(11-d);
			total_cases=1000*k+150*k*d;
			new_cases=100*k+(d*k);
			if k=5 and d=4 then new_cases=-20;
			total_deaths=20*k+3*d;
			total_cases_per_million=total_cases/10+k;
			new_cases_per_million=new_cases/10;
			total_deaths_per_million=total_deaths/5;
			new_deaths_per_million=mod(d*k,7)/3;
			human_development_index=0.4+0.07*k;
			hospital_beds_per_thousand=1+0.5*k;
			diabetes_prevalence=3+k;
			aged_70_older=2+1.5*k;
			if d>=2 then stringency_index=40+k; else stringency_index=.;
			if k<6 then rare_var=.; else rare_var=d;
			output;
		end;
	end;
	drop k d;
	format date yymmdd10.;
run;

%MACRO MISSING_PERCENT(table_in=, percent=, table_out=);
	proc means data=&table_in. noprint;
		output out=missing_data (drop=_type_);
	run;

	data missing_data;
		set missing_data;
		where _Stat_='N';

		if _N_=1 then
			call symput("n_total", _FREQ_);
	run;

	%put &n_total.;

	proc transpose data=missing_data out=missing_data;
	run;

	data missing_data;
		set missing_data;
		where _name_ NE '_FREQ_' and Col1 > (&n_total. * &percent.)/100;
		rename _name_=keep_var;
	run;

	proc sql noprint;
		SELECT keep_var INTO :keep_var separated BY ' ' FROM missing_data;
	quit;

	%put keep_var=&keep_var;

	data &table_out.;
		set &table_in.;
		keep _character_ &keep_var.;
	run;
%mend;

%macro REPLACE_NEG(table_in=, table_out=);
	proc means data=&table_in. NOPRINT;
		output out=negative_data (drop=_freq_ _type_);
	run;

	data negative_data;
		set negative_data;
		where _Stat_='MIN';
	run;

	proc transpose data=negative_data out=negative_data;
	run;

	data negative_data;
		set negative_data;
		where Col1 < 0;
		rename _name_=neg_var;
	run;

	proc sql noprint;
		SELECT neg_var INTO :neg_var separated BY ' ' FROM negative_data;
		SELECT count(*) INTO :nb FROM negative_data;
	quit;

	%put neg_var=&neg_var;
	%put nb=&nb;

	DATA &table_out. (DROP=correct);
		SET &table_in.;

		%do i=1 %to &nb.;
			%let x=%scan(&neg_var, &i., ' ');
			RETAIN correct;

			IF &x. >=0 THEN
				correct=&x;
			ELSE
				&x.=correct;
		%end;
	RUN;

%mend;

%MISSING_PERCENT(table_in=projet.covid, percent=40, table_out=projet.covid);

%REPLACE_NEG(table_in=projet.covid, table_out=projet.covid);

proc means data=projet.covid n nmiss min max maxdec=2;
	var new_cases stringency_index;
run;
