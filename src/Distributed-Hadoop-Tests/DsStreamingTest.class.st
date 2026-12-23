"
I test what a mapper and a reducer of Hadoop Streaming read and write.
"
Class {
	#name : 'DsStreamingTest',
	#superclass : 'TestCase',
	#category : 'Distributed-Hadoop-Tests',
	#package : 'Distributed-Hadoop-Tests'
}

{ #category : 'tests' }
DsStreamingTest >> testKeyThatWouldCutTheLine [

	| job |
	job := DsWordCount new.
	self should: [ (job writerOn: #[  ] writeStream) value: 'a' , String tab , 'b' value: 1 ] raise: DsError.
	self should: [ (job writerOn: #[  ] writeStream) value: 'a' value: 'b' , String lf ] raise: DsError
]

{ #category : 'tests' }
DsStreamingTest >> testLines [

	| lines |
	lines := [ :text | (DsLineStream on: text utf8Encoded readStream) upToEnd asArray ].
	self assertEmpty: (lines value: '').
	self assert: (lines value: String lf) equals: #( '' ).
	self assert: (lines value: 'a' , String lf , String lf , 'b') equals: #( 'a' '' 'b' ).
	self assert: (lines value: 'a' , String lf) equals: #( 'a' )
]

{ #category : 'tests' }
DsStreamingTest >> testLinesLongerThanWhatIsReadAtOnce [

	| expected |
	expected := #( 200000 3 0 70000 ) collect: [ :size | String new: size withAll: (Character value: 233) ].
	self assert: (DsLineStream on: (String lf join: expected) utf8Encoded readStream) upToEnd asArray equals: expected
]

{ #category : 'tests' }
DsStreamingTest >> testValuesOfAKey [

	| values tab |
	tab := String tab.
	values := DsKeyValues on: {
			          ('a' , tab , '1').
			          ('a' , tab , '2').
			          'b'.
			          ('c' , tab , 'x' , tab , 'y') } readStream.
	self assert: values nextKey.
	self assert: values upToEnd asArray equals: #( '1' '2' ).
	self assert: values nextKey.
	self assert: values upToEnd asArray equals: #( '' ).
	self assert: values nextKey.
	self assert: values upToEnd asArray equals: { ('x' , tab , 'y') }.
	self deny: values nextKey
]

{ #category : 'tests' }
DsStreamingTest >> testValuesThatNobodyReads [

	| values keys tab |
	tab := String tab.
	values := DsKeyValues on: {
			          ('a' , tab , '1').
			          ('a' , tab , '2').
			          'b'.
			          ('c' , tab , 'x' , tab , 'y') } readStream.
	keys := OrderedCollection new.
	[ values nextKey ] whileTrue: [ keys add: values key ].
	self assert: keys asArray equals: #( 'a' 'b' 'c' )
]

{ #category : 'tests' }
DsStreamingTest >> testWordCount [

	| tab |
	tab := String tab.
	self assert: (DsWordCount new resultOf: #( 'to be or' '' 'not to be' )) equals: {
			('be' , tab , '2').
			('not' , tab , '1').
			('or' , tab , '1').
			('to' , tab , '2') }
]
