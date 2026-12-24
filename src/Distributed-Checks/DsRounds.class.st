"
I am a program that goes over the same data in rounds. The script `checks/spark_rounds.py` fetches public data, runs the same program with Spark, and writes the data and its answer to a directory. I compute the answer with a pool and say how far it is from that of Spark.

	pool := DsPool workers: 4.
	(DsKMeans on: '/tmp/rounds' in: pool) differenceFromSpark.
	pool stop

I keep the data that each round reads, unless `isKeeping: false` was sent. A round is `next`, and `prepare` comes before the first one.

`DsRoundsReport` runs all my subclasses and measures them.
"
Class {
	#name : 'DsRounds',
	#superclass : 'Object',
	#instVars : [
		'directory',
		'pool',
		'rounds',
		'isKeeping',
		'data',
		'goesToDisk'
	],
	#category : 'Distributed-Checks-Rounds',
	#package : 'Distributed-Checks',
	#tag : 'Rounds'
}

{ #category : 'instance creation' }
DsRounds class >> on: aDirectory in: aPool [

	^ self new
		  setDirectory: aDirectory asFileReference pool: aPool;
		  yourself
]

{ #category : 'comparing' }
DsRounds >> allowedDifference [
	"A sum of floats depends on the order of its parts a little, and the partitions of Spark are others."

	^ 1.0e-9
]

{ #category : 'running' }
DsRounds >> answer [
	"Go over the data in all the rounds, and answer the numbers that come out."

	data := self source.
	isKeeping ifTrue: [ data := self keep: data ].
	^ [
		  self prepare.
		  rounds timesRepeat: [ self next ].
		  self numbers ] ensure: [ self forget ]
]

{ #category : 'comparing' }
DsRounds >> differenceFrom: numbers [
	"Answer the largest difference between two numbers at the same place, as a part of the larger one."

	| expected |
	expected := self expected.
	numbers size = expected size ifFalse: [
			self error: ('{1} numbers instead of {2}' format: {
						 numbers size.
						 expected size }) ].
	^ (numbers with: expected collect: [ :one :other |
			   one = other
				   ifTrue: [ 0 ]
				   ifFalse: [ (one - other) abs / (one abs max: other abs) ] ]) max
]

{ #category : 'comparing' }
DsRounds >> differenceFromSpark [

	^ self differenceFrom: self answer
]

{ #category : 'comparing' }
DsRounds >> expected [
	"The numbers that Spark answered."

	self subclassResponsibility
]

{ #category : 'running' }
DsRounds >> forget [

	data isKept ifTrue: [ data drop ]
]

{ #category : 'accessing' }
DsRounds >> goesToDisk: aBoolean [
	"Whether kept partitions without room in memory go to files. If not, they are computed again."

	goesToDisk := aBoolean
]

{ #category : 'initialization' }
DsRounds >> initialize [

	super initialize.
	isKeeping := true.
	goesToDisk := true
]

{ #category : 'comparing' }
DsRounds >> isComparable [
	"Spark answered after all its rounds only."

	^ rounds = (self spark: 'rounds')
]

{ #category : 'accessing' }
DsRounds >> isKeeping: aBoolean [
	"Whether the workers keep the data that each round reads."

	isKeeping := aBoolean
]

{ #category : 'running' }
DsRounds >> keep: aCollection [

	^ goesToDisk
		  ifTrue: [ aCollection keep ]
		  ifFalse: [ aCollection keepInMemory ]
]

{ #category : 'running' }
DsRounds >> next [
	"One round."

	self subclassResponsibility
]

{ #category : 'running' }
DsRounds >> numbers [
	"What there is after the last round, as an array of numbers."

	self subclassResponsibility
]

{ #category : 'private' }
DsRounds >> points [
	"The measures of each piece of forest, as floats. The last number of a row is 1 for the most frequent kind."

	| format |
	format := DsCsvFormat new.
	1 to: 11 do: [ :each | format column: each as: #float ].
	^ pool csv: directory / 'points.csv' format: format
]

{ #category : 'running' }
DsRounds >> prepare [
	"What there is before the first round."

	self subclassResponsibility
]

{ #category : 'accessing' }
DsRounds >> rounds: anInteger [
	"Fewer than Spark did, to measure only."

	rounds := anInteger
]

{ #category : 'initialization' }
DsRounds >> setDirectory: aFileReference pool: aPool [

	directory := aFileReference.
	pool := aPool.
	rounds := self spark: 'rounds'
]

{ #category : 'running' }
DsRounds >> source [
	"The collection that each round reads."

	self subclassResponsibility
]

{ #category : 'private' }
DsRounds >> spark: aString [
	"What the script wrote under this name."

	^ (STONJSON fromString: (directory / 'answers.json') contents) at: aString
]
