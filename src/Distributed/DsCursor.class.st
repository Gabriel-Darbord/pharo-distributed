"
I stand at one element of a sorted run, and go to the next. I give only the elements that belong to a range.
"
Class {
	#name : 'DsCursor',
	#superclass : 'Object',
	#instVars : [
		'reader',
		'range',
		'order',
		'records',
		'index',
		'number',
		'current'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsCursor class >> on: aPartReader range: aRange order: anOrder number: anInteger [

	^ self new
		  setReader: aPartReader
		  range: aRange
		  order: anOrder
		  number: anInteger;
		  yourself
]

{ #category : 'operations' }
DsCursor >> advance [
	"Go to the next element of the range. Answer whether there is one."

	self advanceInRun ifFalse: [ ^ false ].
	^ (range is: current aboveIn: order) not
]

{ #category : 'private' }
DsCursor >> advanceInRun [

	index := index + 1.
	[ index > records size ] whileTrue: [
			reader atEnd ifTrue: [ ^ false ].
			records := reader next.
			index := 1 ].
	current := records at: index.
	^ true
]

{ #category : 'accessing' }
DsCursor >> current [

	^ current
]

{ #category : 'accessing' }
DsCursor >> number [
	"The place of the run among the others, which decides between equal elements."

	^ number
]

{ #category : 'initialization' }
DsCursor >> setReader: aPartReader range: aRange order: anOrder number: anInteger [

	reader := aPartReader.
	range := aRange.
	order := anOrder.
	number := anInteger.
	records := #(  ).
	index := 0
]

{ #category : 'operations' }
DsCursor >> start [
	"Go to the first element of the range. Answer whether there is one."

	[
		self advanceInRun ifFalse: [ ^ false ].
		range is: current belowIn: order ] whileTrue.
	^ (range is: current aboveIn: order) not
]
