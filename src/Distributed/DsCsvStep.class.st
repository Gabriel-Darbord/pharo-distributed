"
I make a row of each line, as my DsCsvFormat says.

```smalltalk
pool csv: 'sales.csv'
```
"
Class {
	#name : 'DsCsvStep',
	#superclass : 'DsStep',
	#instVars : [
		'format'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'instance creation' }
DsCsvStep class >> format: aFormat [

	^ self new
		  setFormat: aFormat;
		  yourself
]

{ #category : 'operations' }
DsCsvStep >> into: aBlock in: aRun [

	| parser |
	parser := DsCsvParser on: format.
	^ [ :line | aBlock value: (parser rowOf: line) ]
]

{ #category : 'testing' }
DsCsvStep >> keepsPlaces [

	^ true
]

{ #category : 'accessing' }
DsCsvStep >> label [

	format columns ifEmpty: [ ^ 'rows' ].
	^ 'rows with the columns ' , (', ' join: (format columns collect: [ :each | each key printString ]))
]

{ #category : 'initialization' }
DsCsvStep >> setFormat: aFormat [

	format := aFormat
]
