"
I run programs that go over the same data in rounds, with one, two and four workers, with and without kept results. Each answer must be that of Spark, or differ from it by no more than the program allows. I answer the times as a table in Markdown.

	uv run checks/spark_rounds.py /tmp/rounds

	(DsRoundsReport on: '/tmp/rounds') report

Each time is the median of three runs, in milliseconds. It takes some minutes. The two last lines are cases where it does not pay to keep the data.
"
Class {
	#name : 'DsRoundsReport',
	#superclass : 'Object',
	#instVars : [
		'directory',
		'runs',
		'largest',
		'times'
	],
	#category : 'Distributed-Checks-Rounds',
	#package : 'Distributed-Checks',
	#tag : 'Rounds'
}

{ #category : 'instance creation' }
DsRoundsReport class >> on: aDirectory [

	^ self new
		  setDirectory: aDirectory asFileReference;
		  yourself
]

{ #category : 'accessing' }
DsRoundsReport >> cases [
	"What each line says, and how to make its program."

	^ {
		  ('Page rank, 20 rounds' -> [ :pool | DsPageRank on: directory in: pool ]).
		  ('Page rank, 20 rounds, each one a job' -> [ :pool |
			   (DsPageRank on: directory in: pool)
				   isWatching: true;
				   yourself ]).
		  ('k-means, 20 rounds' -> [ :pool | DsKMeans on: directory in: pool ]).
		  ('Logistic regression, 20 rounds' -> [ :pool | DsLogisticRegression on: directory in: pool ]).
		  ('Logistic regression, 1 round' -> [ :pool |
			   (DsLogisticRegression on: directory in: pool)
				   rounds: 1;
				   yourself ]).
		  ('Sum of 4000000 numbers, 20 rounds' -> [ :pool | DsRepeatedSum on: directory in: pool ]) }
]

{ #category : 'private' }
DsRoundsReport >> check: aProgram with: numbers [

	| difference |
	difference := aProgram differenceFrom: numbers.
	difference > aProgram allowedDifference ifTrue: [
		self error: aProgram class name , ' differs from Spark by ' , difference printString ].
	largest := largest max: difference
]

{ #category : 'initialization' }
DsRoundsReport >> initialize [

	super initialize.
	runs := 3
]

{ #category : 'private' }
DsRoundsReport >> measureIn: aPool [
	"For each case, the time without kept data and with them."

	times add: (self cases collect: [ :each |
				 #( false true ) collect: [ :isKeeping |
						 ((1 to: runs) collect: [ :run |
								  self millisecondsOf: ((each value value: aPool)
										   isKeeping: isKeeping;
										   yourself) ]) median ] ])
]

{ #category : 'private' }
DsRoundsReport >> millisecondsOf: aProgram [

	| numbers milliseconds |
	Smalltalk garbageCollect.
	milliseconds := [ numbers := aProgram answer ] timeToRun asMilliSeconds.
	aProgram isComparable ifTrue: [ self check: aProgram with: numbers ].
	^ milliseconds asInteger
]

{ #category : 'reporting' }
DsRoundsReport >> report [

	times := OrderedCollection new.
	largest := 0.
	#( 1 2 4 ) do: [ :count | DsPool workers: count do: [ :pool | self measureIn: pool ] ].
	^ String streamContents: [ :stream |
			  stream
				  nextPutAll:
					  '| Program | 1 worker: computed again | kept | 2 workers: computed again | kept | 4 workers: computed again | kept |';
				  lf;
				  nextPutAll: '| --- | ---: | ---: | ---: | ---: | ---: | ---: |';
				  lf.
			  self cases doWithIndex: [ :each :index |
					  stream
						  nextPutAll: '| ';
						  nextPutAll: each key.
					  times do: [ :all |
							  stream
								  nextPutAll: ' | ';
								  nextPutAll: (' | ' join: ((all at: index) collect: [ :milliseconds | milliseconds asString ])) ].
					  stream
						  nextPutAll: ' |';
						  lf ].
			  stream
				  lf;
				  nextPutAll: 'Largest difference from Spark: ';
				  print: largest ]
]

{ #category : 'accessing' }
DsRoundsReport >> runs: anInteger [

	runs := anInteger
]

{ #category : 'initialization' }
DsRoundsReport >> setDirectory: aFileReference [

	directory := aFileReference
]
