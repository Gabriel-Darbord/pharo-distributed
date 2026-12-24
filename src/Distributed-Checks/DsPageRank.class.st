"
I rank pages by the links between them. In each round, a page gives its rank in equal parts to the pages it links to. Its next rank is 0.15, and 0.85 times what it was given. A page without links gives nothing.

A rank is a whole number, where 1 is written 1000000000000. The sum of whole numbers does not depend on their order, so that two right answers are equal to the last digit.

The pages with their links are cut by key, and the ranks in the same way: only the parts that pages give move from worker to worker.

All my rounds are one job. With `isWatching: true` each round is a job, which keeps the ranks and forgets those of the round before, like a program that looks at each round whether it can stop.
"
Class {
	#name : 'DsPageRank',
	#superclass : 'DsRounds',
	#instVars : [
		'ranks',
		'isWatching'
	],
	#category : 'Distributed-Checks-Rounds',
	#package : 'Distributed-Checks',
	#tag : 'Rounds'
}

{ #category : 'comparing' }
DsPageRank >> allowedDifference [

	^ 0
]

{ #category : 'comparing' }
DsPageRank >> expected [

	^ (directory / 'ranks.csv') contents lines flatCollect: [ :line | ($, split: line) collect: [ :each | each asInteger ] ]
]

{ #category : 'running' }
DsPageRank >> forget [

	super forget.
	ranks ifNotNil: [ self forgetRanks: ranks ]
]

{ #category : 'running' }
DsPageRank >> forgetRanks: aCollection [

	aCollection isKept ifTrue: [ aCollection drop ]
]

{ #category : 'initialization' }
DsPageRank >> initialize [

	super initialize.
	isWatching := false
]

{ #category : 'accessing' }
DsPageRank >> isWatching: aBoolean [
	"Whether each round is a job, which keeps its ranks."

	isWatching := aBoolean
]

{ #category : 'running' }
DsPageRank >> next [

	| parts sums before |
	parts := (data join: ranks) flatCollect: [ :each |
			         | targets part |
			         targets := each value first.
			         targets ifNotEmpty: [
					         part := each value second // targets size.
					         targets collect: [ :target | target -> part ] ] ].
	sums := parts reduceByKey: [ :a :b | a + b ].
	before := ranks.
	ranks := (data leftJoin: sums) collectValues: [ :pair | (pair second ifNil: [ 0 ]) * 85 // 100 + 150000000000 ].
	isWatching ifTrue: [
			ranks := ranks keep.
			ranks size.
			self forgetRanks: before ]
]

{ #category : 'running' }
DsPageRank >> numbers [
	"The pages in their order, and the rank of each."

	^ (ranks asArray sort: [ :a :b | a key < b key ]) flatCollect: [ :each |
			  {
				  each key.
				  each value } ]
]

{ #category : 'running' }
DsPageRank >> prepare [

	ranks := data collectValues: [ :each | 1000000000000 ]
]

{ #category : 'running' }
DsPageRank >> source [
	"Each page, with the pages it links to."

	| links pages targets |
	links := pool csv: directory / 'links.csv' format: (DsCsvFormat new
			          column: 1 as: #integer;
			          column: 2 as: #integer;
			          yourself).
	targets := (links collect: [ :each | each first -> each second ]) groupByKey.
	pages := (links flatCollect: [ :each | each ]) distinct collect: [ :each | each -> nil ].
	^ (pages leftJoin: targets) collectValues: [ :pair | pair second ifNil: [ #(  ) ] ifNotNil: [ :all | all asArray ] ]
]
