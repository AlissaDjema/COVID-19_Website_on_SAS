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

%macro GROUPE_PAYS();
	data pays;
		set projet.covid;
		where date=mdy(11, 01, 2020) and continent ne "World";
	run;

	PROC UNIVARIATE DATA=pays noprint;
		/* Grâce à la PROC UNIVARIATE nous formons 3 groupes selon la distribution des quantiles pour chaque variable*/
		VAR total_deaths_per_million human_development_index 
			hospital_beds_per_thousand diabetes_prevalence;
		OUTPUT OUT=TEMP PCTLPTS=33 66 PCTLPRE=deaths_ IDH_ bed_ diab_ PCTLNAME=q33 
			q66;
	RUN;

	data _null_;
		set TEMP;
		call symput("deaths_q33", deaths_q33);
		call symput("deaths_q66", deaths_q66);
		call symput("IDH_q33", IDH_q33);
		call symput("IDH_q66", IDH_q66);
		call symput("Bed_q33", Bed_q33);
		call symput("Bed_q66", Bed_q66);
		call symput("diab_q33", diab_q33);
		call symput("diab_q66", diab_q66);
	run;

	PROC FORMAT library=work;
		VALUE Format_deaths 
			0- &deaths_q33.="Premier tier des pays ayant le moins de morts /million"
			&deaths_q33.<- &deaths_q66.="Deuxieme tier ayant le moins de morts /million"
			&deaths_q66.<- high="Dernier tier ayant le plus de morts /million";
		VALUE Format_IDH 0- &IDH_q33.="Premier tier des pays ayant le plus petit IDH"
			&IDH_q33.<- &IDH_q66.="Deuxieme tier ayant le plus petit IDH"
			&IDH_q66.<- 1="Dernier tier ayant le plus gros IDH";
		VALUE Format_BED 
			0- &BED_q33.="Premier tier des pays ayant le moins de lits /millier"
			&BED_q33.<- &BED_q66.="Deuxieme tier ayant le moins de lits /millier"
			&BED_q66.<- high="Dernier tier ayant le plus de lits /millier";
		VALUE Format_DIAB 
			0- &DIAB_q33.="Premier tier des pays ayant le moins de diabètes"
			&DIAB_q33.<- &DIAB_q66.="Deuxieme tier ayant le moins de diabètes"
			&DIAB_q66.<- 100="Dernier tier ayant le plus de diabètes";
	RUN;

	PROC UNIVARIATE DATA=pays noprint;
		VAR aged_70_older;
		OUTPUT OUT=TEMP PCTLPTS=50 PCTLPRE=aged70_ PCTLNAME=q50;
	RUN;

	data _null_;
		set TEMP;
		call symput("aged70_q50", aged70_q50);
	run;

	proc format library=work;
		value format_age 
			0 - &aged70_q50.="Pays où la part des plus de 70 ans est la plus faible"
			&aged70_q50. - 100="Pays où la part des plus de 70 ans est la plus grande";
	run;

%mend;

%MACRO APPLY_FORMAT(table_in=, table_out=);
	data &table_out.;
		set &table_in.;
		groupe_IHD=human_development_index;
		groupe_deaths=total_deaths_per_million;
		groupe_bed=hospital_beds_per_thousand;
		groupe_diab=diabetes_prevalence;
		group_70=aged_70_older;
		format groupe_IHD Format_IDH. groupe_deaths Format_deaths. groupe_bed 
			Format_bed. groupe_diab Format_diab. group_70 format_age.;
	run;

%mend;

%macro transfo_crossfreq(var=, var2=);
	ods exclude all;
	ods output CrossTabFreqs=freq_tab (drop=table _table_ frequency _type_ 
		missing);

	proc freq data=pays;
		tables (&var.) * &var2. / nofreq nopercent norow;
	run;

	PROC SORT DATA=freq_tab OUT=freq_tab;
		BY &var.;
	RUN;

	data freq_tab;
		set freq_tab;
		where colpercent ne .;
	run;

	PROC TRANSPOSE DATA=freq_tab OUT=freq_tab;
		id &var2.;
		by &var.;
	run;

	data freq_tab;
		set freq_tab;
		drop _name_ _label_;
	run;

	ods output clear;
	ods exclude none;
%mend;

%GROUPE_PAYS;
%APPLY_FORMAT(table_in=pays, table_out=pays);
%APPLY_FORMAT(table_in=projet.covid, table_out=projet.covid);

%transfo_crossfreq(var=groupe_bed, var2=continent);

proc print data=freq_tab;
run;
