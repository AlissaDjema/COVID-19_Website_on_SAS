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

/* 1. CREATION FORMAT fmois : POUR EXTRAIRE LE MOISs*/
PROC FORMAT library=work;
	VALUE Fmois 1="Janvier" 2="Fevrier" 3="Mars" 4="Avril" 5="Mai" 6="Juin" 
		7="Juillet" 8="Aout" 9="Septembre" 10="Octobre" 11="Novembre" 12="Decembre";
RUN;


data Projet.Covid;
	set projet.covid;
	mois=month(date);
	format mois Fmois.;
	where location ne "International";

	/*Comme on ne comprend pas cette modalité, donc on supprime*/
	if continent=' ' then
		continent="World";
	continent=compress(continent);

	if total_deaths_per_million=. then
		total_deaths_per_million=0;

	if total_cases_per_million ne 0 then
		deaths_per_cases=(total_deaths_per_million / total_cases_per_million)*100;

	/*Pourcentage de mortalité des personnes atteintes du covid*/
run;

%macro MAX_BY_MONTH(table_in=, table_out=, nb=, var_use=);
	data continent_for_analyse;
		set &table_in.;
		where continent ne "World" and mois ne 11 and mois ne 12;
	run;

	%do i=1 %to &nb.;
		%let x=%scan(&var_use., &i., ' ');

		PROC MEANS DATA=continent_for_analyse (drop=date) MAX noprint;
			class mois;
			var &x.;
			OUTPUT OUT=MAX_&x. (drop=_TYPE_ _FREQ_) max=&x.
			maxid(&x.(continent))=Continent&i.
			maxid(&x.(location))=Pays&i.;
		RUN;

	%end;

	data &table_out.;
		set MAX_%scan(&var_use., 1, ' ');
	run;

	%do i=2 %to &nb.;
		%let x=%scan(&var_use., &i., ' ');

		data &table_out.;
			merge &table_out. MAX_&x.;
			by mois;
		run;

	%end;
%mend;

%MAX_BY_MONTH(table_in=projet.covid, table_out=max_continent, nb=2, var_use=total_cases_per_million new_cases_per_million);

proc print data=max_continent;
run;
